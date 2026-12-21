#!/usr/bin/env Rscript

# Stock-pond wildlife analysis used in the manuscript
#
# This is the paper-only version of the original reanalysis script. It creates:
#   - manuscript Tables 1-4 and the descriptive summaries quoted in the text;
#   - Figure 2: Bray-Curtis hierarchical clustering and PCoA;
#   - Figure 3: species-by-pond clustered heat map;
#   - Figure 4: bird Hill diversity and ecological-group richness; and
#   - Figure 5: classified bat-call totals.
# Figure 1 and the landscape metrics are reproduced separately using the
# historical geographic data and scripts in geography/.


required_packages <- c(
  "readr", "readxl", "dplyr", "tidyr", "tibble", "purrr",
  "ggplot2", "cowplot", "ggrepel", "scales", "vegan", "pheatmap"
)

missing_packages <- setdiff(required_packages, rownames(installed.packages()))
if (length(missing_packages) > 0L) {
  stop(
    paste0(
      "Install the missing packages, then rerun:\n",
      "install.packages(c(",
      paste(sprintf('"%s"', missing_packages), collapse = ", "),
      "))"
    ),
    call. = FALSE
  )
}

suppressPackageStartupMessages({
  library(readr)
  library(readxl)
  library(dplyr)
  library(tidyr)
  library(tibble)
  library(purrr)
  library(ggplot2)
  library(cowplot)
  library(ggrepel)
  library(scales)
  library(vegan)
  library(pheatmap)
})

options(dplyr.summarise.inform = FALSE, scipen = 999)
set.seed(20260724)

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------

args <- commandArgs(trailingOnly = TRUE)

input_path <- if (length(args) >= 1L) {
  args[[1L]]
} else {
  "PeriubranRural pond wildlife manuscript data.xlsx"
}

if (!file.exists(input_path)) {
  stop(
    paste0(
      "Input file not found: ", input_path, "\n",
      "Pass the Excel workbook or normalized CSV as the first argument."
    ),
    call. = FALSE
  )
}

input_path <- normalizePath(input_path, mustWork = TRUE)

output_dir <- if (length(args) >= 2L) {
  args[[2L]]
} else {
  file.path(dirname(input_path), "stock_pond_manuscript_output")
}

figure_dir <- file.path(output_dir, "figures")
table_dir <- file.path(output_dir, "tables")
dir.create(figure_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(table_dir, recursive = TRUE, showWarnings = FALSE)

# ---------------------------------------------------------------------------
# Study metadata and plot style
# ---------------------------------------------------------------------------

pond_levels <- c("PUSP", "PUMP", "PULP", "RSP", "RMP", "RLP")
periurban_ponds <- c("PUSP", "PUMP", "PULP")
rural_ponds <- c("RSP", "RMP", "RLP")

pond_labels <- c(
  PUSP = "Urban-edge S",
  PUMP = "Urban-edge M",
  PULP = "Urban-edge L",
  RSP = "Rural S",
  RMP = "Rural M",
  RLP = "Rural L"
)

pond_metadata <- tibble(
  pond = pond_levels,
  pond_label = unname(pond_labels[pond_levels]),
  site = factor(
    c(rep("Urban-edge", 3L), rep("Rural", 3L)),
    levels = c("Urban-edge", "Rural")
  ),
  pond_size = factor(
    rep(c("Small", "Medium", "Large"), 2L),
    levels = c("Small", "Medium", "Large")
  )
)

site_colors <- c("Urban-edge" = "#0072B2", "Rural" = "#D55E00")

theme_wildlife <- function(base_size = 11) {
  cowplot::theme_minimal_hgrid(
    font_size = base_size,
    rel_small = 0.9,
    color = "grey88"
  ) +
    theme(
      plot.title.position = "plot",
      plot.caption.position = "plot",
      axis.text = element_text(color = "grey25"),
      axis.title = element_text(color = "grey25"),
      strip.text = element_text(face = "bold", color = "grey20"),
      strip.background = element_blank(),
      legend.title = element_text(face = "bold"),
      panel.spacing = grid::unit(1.1, "lines")
    )
}

theme_set(theme_wildlife())

save_figure <- function(plot_object, file_stem, width, height) {
  ggsave(
    filename = file.path(figure_dir, paste0(file_stem, ".png")),
    plot = plot_object,
    width = width,
    height = height,
    units = "in",
    dpi = 320,
    bg = "white",
    limitsize = FALSE
  )
  
  ggsave(
    filename = file.path(figure_dir, paste0(file_stem, ".pdf")),
    plot = plot_object,
    width = width,
    height = height,
    units = "in",
    bg = "white",
    limitsize = FALSE
  )
}

# ---------------------------------------------------------------------------
# Import and validate manuscript Table 1
# ---------------------------------------------------------------------------

required_columns <- c("code", "common_name", "group", pond_levels, "total")

read_wildlife_table <- function(path, pond_columns) {
  extension <- tolower(tools::file_ext(path))
  
  if (extension %in% c("xlsx", "xls")) {
    workbook_sheets <- readxl::excel_sheets(path)
    summary_sheet_index <- which(
      tolower(trimws(workbook_sheets)) == "summary table"
    )
    
    if (length(summary_sheet_index) == 0L) {
      stop(
        paste0(
          "The workbook must contain a sheet named 'summary table'. ",
          "Available sheets: ", paste(workbook_sheets, collapse = ", ")
        ),
        call. = FALSE
      )
    }
    
    workbook_table <- readxl::read_excel(
      path,
      sheet = workbook_sheets[[summary_sheet_index[[1L]]]],
      skip = 2L,
      col_names = c("common_name_full", "group", "code", pond_columns),
      col_types = c("text", "text", "text", rep("numeric", 6L)),
      na = c("", "NA", "-", "--"),
      trim_ws = TRUE,
      .name_repair = "minimal"
    ) |>
      filter(!if_all(everything(), is.na)) |>
      mutate(
        across(all_of(pond_columns), ~ replace_na(.x, 0)),
        common_name_full = trimws(common_name_full),
        common_name = trimws(
          sub(
            "[[:space:]]*\\([^()]+\\)[[:space:]]*$",
            "",
            common_name_full
          )
        ),
        group = trimws(group),
        code = trimws(code)
      ) |>
      filter(!is.na(code), nzchar(code))
    
    workbook_table$total <- rowSums(
      as.data.frame(workbook_table[pond_columns])
    )
    
    return(
      workbook_table |>
        select(code, common_name, group, all_of(pond_columns), total)
    )
  }
  
  if (extension == "csv") {
    return(
      readr::read_csv(
        path,
        show_col_types = FALSE,
        progress = FALSE,
        name_repair = "minimal"
      )
    )
  }
  
  stop(
    paste0(
      "Unsupported input type '.", extension,
      "'. Use the supplied workbook or a normalized CSV."
    ),
    call. = FALSE
  )
}

table1_raw <- read_wildlife_table(input_path, pond_levels)

missing_columns <- setdiff(required_columns, names(table1_raw))
if (length(missing_columns) > 0L) {
  stop(
    paste("Missing required columns:", paste(missing_columns, collapse = ", ")),
    call. = FALSE
  )
}

if (anyDuplicated(table1_raw$code)) {
  duplicated_codes <- unique(table1_raw$code[duplicated(table1_raw$code)])
  stop(
    paste("Duplicate taxon codes:", paste(duplicated_codes, collapse = ", ")),
    call. = FALSE
  )
}

count_columns <- c(pond_levels, "total")

table1 <- table1_raw |>
  mutate(
    across(all_of(count_columns), ~ suppressWarnings(as.numeric(.x))),
    group = trimws(group),
    group = case_when(
      tolower(group) %in% c("raptors and vultures", "raptors & vultures") ~
        "Raptors and vultures",
      tolower(group) %in% c(
        "wading birds and waterfowl",
        "wading birds & waterfowl"
      ) ~ "Wading birds and waterfowl",
      tolower(group) %in% c(
        "ground and open-country",
        "ground/open-country",
        "ground and open country"
      ) ~ "Ground/open-country birds",
      tolower(group) == "perching birds" ~ "Perching birds",
      TRUE ~ group
    )
  )

if (anyNA(table1[count_columns])) {
  stop("At least one pond count or row total is missing or non-numeric.", call. = FALSE)
}

if (any(as.matrix(table1[count_columns]) < 0)) {
  stop("Counts must be non-negative.", call. = FALSE)
}

if (any(as.matrix(table1[count_columns]) %% 1 != 0)) {
  stop("Counts must be whole numbers.", call. = FALSE)
}

calculated_row_totals <- rowSums(as.data.frame(table1[pond_levels]))
bad_total_rows <- which(calculated_row_totals != table1$total)

if (length(bad_total_rows) > 0L) {
  stop(
    paste0(
      "The printed row total does not equal the six pond cells for: ",
      paste(table1$code[bad_total_rows], collapse = ", ")
    ),
    call. = FALSE
  )
}

observed_taxa <- table1 |>
  mutate(calculated_total = calculated_row_totals) |>
  filter(calculated_total > 0)

if (nrow(observed_taxa) == 0L) {
  stop("No taxon has a positive count.", call. = FALSE)
}

# Ponds are rows and taxa are columns for community analyses.
community <- t(as.matrix(observed_taxa[pond_levels]))
storage.mode(community) <- "numeric"
rownames(community) <- pond_levels
colnames(community) <- observed_taxa$code

# Taxa are rows and ponds are columns for the clustered heat map.
taxon_pond_table <- as.matrix(observed_taxa[pond_levels])
storage.mode(taxon_pond_table) <- "numeric"
rownames(taxon_pond_table) <- observed_taxa$code

counts_long <- observed_taxa |>
  select(code, common_name, group, all_of(pond_levels)) |>
  pivot_longer(
    cols = all_of(pond_levels),
    names_to = "pond",
    values_to = "table_records"
  ) |>
  mutate(pond = factor(pond, levels = pond_levels)) |>
  left_join(pond_metadata, by = "pond")

# ---------------------------------------------------------------------------
# Descriptive summaries used in Tables 1-2 and the Results text
# ---------------------------------------------------------------------------

diversity_metrics <- function(x) {
  positive <- as.numeric(x[x > 0])
  total_records <- sum(positive)
  richness <- length(positive)
  
  if (total_records == 0) {
    return(tibble(
      table_records = 0,
      hill_q0 = 0,
      hill_q1 = 0,
      hill_q2 = 0
    ))
  }
  
  probabilities <- positive / total_records
  shannon_entropy <- -sum(probabilities * log(probabilities))
  simpson_concentration <- sum(probabilities^2)
  
  tibble(
    table_records = total_records,
    hill_q0 = richness,
    hill_q1 = exp(shannon_entropy),
    hill_q2 = 1 / simpson_concentration
  )
}

alpha_by_pond <- purrr::map_dfr(pond_levels, function(current_pond) {
  bind_cols(
    tibble(pond = current_pond),
    diversity_metrics(community[current_pond, ])
  )
}) |>
  left_join(pond_metadata, by = "pond") |>
  select(
    pond, pond_label, site, pond_size,
    table_records, hill_q0, hill_q1, hill_q2
  )

site_summary <- tibble(
  site = c("Urban-edge", "Rural"),
  table_records = c(
    sum(community[periurban_ponds, , drop = FALSE]),
    sum(community[rural_ponds, , drop = FALSE])
  ),
  observed_richness = c(
    sum(colSums(community[periurban_ponds, , drop = FALSE]) > 0),
    sum(colSums(community[rural_ponds, , drop = FALSE]) > 0)
  )
)

species_occurrence <- observed_taxa |>
  transmute(
    code,
    common_name,
    group,
    total_records = calculated_total
  )

species_occurrence$periurban_records <- rowSums(
  as.data.frame(observed_taxa[periurban_ponds])
)
species_occurrence$rural_records <- rowSums(
  as.data.frame(observed_taxa[rural_ponds])
)

species_occurrence <- species_occurrence |>
  mutate(
    occurrence_status = case_when(
      periurban_records > 0 & rural_records > 0 ~ "Both properties",
      periurban_records > 0 ~ "Urban-edge only",
      rural_records > 0 ~ "Rural only",
      TRUE ~ "Unobserved"
    )
  )

bird_group_levels <- c(
  "Perching birds",
  "Raptors and vultures",
  "Wading birds and waterfowl",
  "Ground/open-country birds"
)

bird_taxa <- observed_taxa |>
  filter(group %in% bird_group_levels)

if (nrow(bird_taxa) == 0L) {
  stop(
    "No bird taxa were recognized. Check the ecological-group labels.",
    call. = FALSE
  )
}

taxonomic_class_by_site <- counts_long |>
  mutate(
    broad_group = if_else(
      group %in% bird_group_levels,
      "Birds",
      "Mammals and reptiles"
    ),
    site = as.character(site)
  ) |>
  group_by(site, broad_group, code) |>
  summarise(table_records = sum(table_records), .groups = "drop") |>
  group_by(site, broad_group) |>
  summarise(
    table_records = sum(table_records),
    observed_richness = sum(table_records > 0),
    .groups = "drop"
  )

bird_community <- t(as.matrix(bird_taxa[pond_levels]))
storage.mode(bird_community) <- "numeric"
rownames(bird_community) <- pond_levels
colnames(bird_community) <- bird_taxa$code

bird_alpha_by_pond <- purrr::map_dfr(pond_levels, function(current_pond) {
  bind_cols(
    tibble(pond = current_pond),
    diversity_metrics(bird_community[current_pond, ])
  )
}) |>
  left_join(pond_metadata, by = "pond") |>
  select(
    pond, pond_label, site, pond_size,
    table_records, hill_q0, hill_q1, hill_q2
  )

bird_group_richness <- tidyr::expand_grid(
  pond = pond_levels,
  ecological_group = bird_group_levels
) |>
  left_join(
    counts_long |>
      mutate(pond = as.character(pond)) |>
      filter(group %in% bird_group_levels) |>
      group_by(pond, group) |>
      summarise(
        observed_richness = sum(table_records > 0),
        .groups = "drop"
      ) |>
      rename(ecological_group = group),
    by = c("pond", "ecological_group")
  ) |>
  mutate(observed_richness = coalesce(observed_richness, 0L)) |>
  left_join(pond_metadata, by = "pond")

# ---------------------------------------------------------------------------
# Bray-Curtis dissimilarity, PCoA, and descriptive clustering
# ---------------------------------------------------------------------------

bray_distance <- vegan::vegdist(community, method = "bray", binary = FALSE)
bray_matrix <- as.matrix(bray_distance)

bray_pair_indices <- which(upper.tri(bray_matrix), arr.ind = TRUE)
bray_pairs <- tibble(
  pond_1 = rownames(bray_matrix)[bray_pair_indices[, "row"]],
  pond_2 = colnames(bray_matrix)[bray_pair_indices[, "col"]],
  bray_curtis = bray_matrix[bray_pair_indices]
) |>
  left_join(
    pond_metadata |>
      transmute(pond_1 = pond, site_1 = as.character(site)),
    by = "pond_1"
  ) |>
  left_join(
    pond_metadata |>
      transmute(pond_2 = pond, site_2 = as.character(site)),
    by = "pond_2"
  ) |>
  mutate(
    property_comparison = if_else(
      site_1 == site_2,
      "Within property",
      "Between properties"
    )
  )

bray_summary <- bind_rows(
  bray_pairs |>
    summarise(
      comparison = "All pond pairs",
      n_pairs = n(),
      mean_dissimilarity = mean(bray_curtis),
      minimum_dissimilarity = min(bray_curtis),
      maximum_dissimilarity = max(bray_curtis)
    ),
  bray_pairs |>
    group_by(property_comparison) |>
    summarise(
      comparison = first(property_comparison),
      n_pairs = n(),
      mean_dissimilarity = mean(bray_curtis),
      minimum_dissimilarity = min(bray_curtis),
      maximum_dissimilarity = max(bray_curtis),
      .groups = "drop"
    ) |>
    select(-property_comparison)
)

# Lingoes correction is applied because Bray-Curtis is not necessarily
# Euclidean. The ordination remains descriptive for these six ponds.
pcoa_result <- vegan::wcmdscale(
  bray_distance,
  k = 2,
  eig = TRUE,
  add = "lingoes"
)

pcoa_scores <- as.data.frame(pcoa_result$points)
names(pcoa_scores)[1:2] <- c("PCoA1", "PCoA2")

pcoa_scores <- pcoa_scores |>
  rownames_to_column("pond") |>
  as_tibble() |>
  left_join(pond_metadata, by = "pond")

pcoa_positive_eigenvalues <- pcoa_result$eig[pcoa_result$eig > 0]
pcoa_axis_variance_percent <- 100 * pcoa_positive_eigenvalues /
  sum(pcoa_positive_eigenvalues)

pcoa_summary <- tibble(
  correction = "Lingoes",
  additive_constant = pcoa_result$ac,
  pcoa_1_percent = pcoa_axis_variance_percent[[1L]],
  pcoa_2_percent = pcoa_axis_variance_percent[[2L]],
  first_two_axes_percent = sum(pcoa_axis_variance_percent[1:2])
)

species_profiles <- sweep(
  taxon_pond_table,
  MARGIN = 1L,
  STATS = rowSums(taxon_pond_table),
  FUN = "/"
)

species_cluster <- stats::hclust(
  stats::dist(sqrt(species_profiles), method = "euclidean"),
  method = "average"
)

pond_cluster <- stats::hclust(
  stats::as.dist(bray_matrix),
  method = "average"
)

# ---------------------------------------------------------------------------
# Bat-call summary used in manuscript Table 3 and Figure 5
# ---------------------------------------------------------------------------

bat_calls <- tribble(
  ~code,  ~common_name,                  ~rural_l, ~periurban_l,
  "LABO", "Eastern red bat",                 28,          112,
  "TABR", "Mexican free-tailed bat",          7,           41,
  "NYHU", "Evening bat",                     11,           21,
  "MYVE", "Cave myotis",                     17,           22,
  "PESU", "Tricolored bat",                   3,            3,
  "LANO", "Silver-haired bat",                1,            7,
  "LACI", "Hoary bat",                        0,            2
) |>
  mutate(species_label = paste0(common_name, " (", code, ")"))

# ---------------------------------------------------------------------------
# Table 4: relative composition of Table 1 records
# ---------------------------------------------------------------------------

# The eight most abundant taxa overall are shown separately; the others
# are pooled. Percentages are calculated within each pond.
top_n_taxa <- 8L

top_taxon_codes <- observed_taxa |>
  arrange(desc(calculated_total), common_name) |>
  slice_head(n = top_n_taxa) |>
  pull(code)

composition_data <- counts_long |>
  mutate(
    taxon = if_else(
      code %in% top_taxon_codes,
      paste0(common_name, " (", code, ")"),
      "Other taxa"
    )
  ) |>
  group_by(pond, site, taxon) |>
  summarise(table_records = sum(table_records), .groups = "drop") |>
  group_by(pond) |>
  mutate(proportion = table_records / sum(table_records)) |>
  ungroup()

taxon_order <- observed_taxa |>
  filter(code %in% top_taxon_codes) |>
  arrange(desc(calculated_total), common_name) |>
  transmute(taxon = paste0(common_name, " (", code, ")")) |>
  pull(taxon)

composition_data <- composition_data |>
  mutate(
    taxon = factor(taxon, levels = c(taxon_order, "Other taxa")),
    pond = factor(pond, levels = pond_levels)
  )

# Use the same relative composition as the original figure, but export the
# percentages in the layout of manuscript Table 4 (one row per taxon).
composition_table <- composition_data |>
  arrange(taxon, pond) |>
  transmute(
    taxon = sub(" \\([^)]+\\)$", "", as.character(taxon)),
    pond = as.character(pond),
    percent = round(100 * proportion, 1)
  ) |>
  pivot_wider(names_from = pond, values_from = percent) |>
  select(taxon, all_of(pond_levels))

# Use sentence case for table labels, as in the revised manuscript.
composition_table <- composition_table |>
  mutate(taxon = paste0(toupper(substr(taxon, 1, 1)),
                        tolower(substr(taxon, 2, nchar(taxon)))))

# ---------------------------------------------------------------------------
# Figure 2: Bray-Curtis clustering and PCoA
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Panel A: average-linkage clustering of the six ponds
# ---------------------------------------------------------------------------

# Convert the existing hclust object to ggplot segment coordinates.
# Using the existing pond_cluster keeps the clustering identical to the
# pond dendrogram in the species-by-pond heat map.
n_leaves <- length(pond_cluster$order)
leaf_x <- numeric(n_leaves)
leaf_x[pond_cluster$order] <- seq_len(n_leaves)

node_x <- numeric(n_leaves - 1L)
node_y <- numeric(n_leaves - 1L)
branches <- vector("list", n_leaves - 1L)

get_node <- function(k) {
  if (k < 0L) {
    c(x = leaf_x[-k], y = 0)
  } else {
    c(x = node_x[k], y = node_y[k])
  }
}

for (i in seq_len(n_leaves - 1L)) {
  left <- get_node(pond_cluster$merge[i, 1L])
  right <- get_node(pond_cluster$merge[i, 2L])
  h <- pond_cluster$height[i]
  
  branches[[i]] <- tibble::tibble(
    x = c(left[["x"]], left[["x"]], right[["x"]]),
    xend = c(left[["x"]], right[["x"]], right[["x"]]),
    y = c(left[["y"]], h, right[["y"]]),
    yend = rep(h, 3L)
  )
  
  node_x[i] <- mean(c(left[["x"]], right[["x"]]))
  node_y[i] <- h
}

cluster_segments <- dplyr::bind_rows(branches)

cluster_tips <- tibble::tibble(
  pond = pond_cluster$labels[pond_cluster$order],
  x = seq_len(n_leaves),
  y = 0
) |>
  dplyr::left_join(pond_metadata, by = "pond")

cluster_plot <- ggplot() +
  geom_segment(
    data = cluster_segments,
    aes(x = x, y = y, xend = xend, yend = yend),
    color = "grey25",
    linewidth = 0.65
  ) +
  geom_point(
    data = cluster_tips,
    aes(x = x, y = y, fill = site),
    shape = 21,
    size = 3.4,
    stroke = 0.6,
    color = "white"
  ) +
  scale_fill_manual(values = site_colors, name = NULL) +
  scale_x_continuous(
    breaks = cluster_tips$x,
    labels = cluster_tips$pond_label,
    expand = expansion(add = 0.5)
  ) +
  scale_y_continuous(
    breaks = seq(0, 1, by = 0.2),
    limits = c(0, 1),
    expand = expansion(add = c(0.035, 0.015))
  ) +
  labs(x = NULL, y = "Bray-Curtis dissimilarity") +
  theme_wildlife() +
  theme(
    axis.text.x = element_text(angle = 35, hjust = 1),
    panel.grid.minor = element_blank(),
    legend.position = "none"
  )

# ---------------------------------------------------------------------------
# Panel B: original PCoA with descriptive property ellipses
# ---------------------------------------------------------------------------

# Each property has only three ponds. Avoid stat_ellipse(type = "t") or
# a 95% confidence ellipse: neither would support an inferential comparison
# here. Instead draw a covariance ellipse that encloses the three actual
# PCoA scores, with a small visual margin (3%).
make_property_ellipse <- function(dat) {
  xy <- as.matrix(dat[, c("PCoA1", "PCoA2")])
  center <- colMeans(xy)
  covariance <- stats::cov(xy)
  
  # Radius based on the largest observed Mahalanobis distance.
  radius <- 1.03 * sqrt(max(stats::mahalanobis(xy, center, covariance)))
  
  theta <- seq(0, 2 * pi, length.out = 240L)
  circle <- cbind(cos(theta), sin(theta))
  
  # chol(S) gives a row-vector transformation with covariance S.
  ellipse_xy <- sweep(
    radius * (circle %*% chol(covariance)),
    MARGIN = 2L,
    STATS = center,
    FUN = "+"
  )
  
  tibble::tibble(
    PCoA1 = ellipse_xy[, 1L],
    PCoA2 = ellipse_xy[, 2L],
    site = dat$site[[1L]]
  )
}

pcoa_ellipses <- split(pcoa_scores, pcoa_scores$site, drop = TRUE) |>
  lapply(make_property_ellipse) |>
  dplyr::bind_rows()

# Give both coordinate axes the same scale and enough room for all ellipses.
# Center the view on the observed data and use modest padding.
x_range <- range(c(pcoa_scores$PCoA1, pcoa_ellipses$PCoA1))
y_range <- range(c(pcoa_scores$PCoA2, pcoa_ellipses$PCoA2))
half_span <- 0.58 * max(diff(x_range), diff(y_range))
x_limits <- mean(x_range) + c(-half_span, half_span)
y_limits <- mean(y_range) + c(-half_span, half_span)

# Original PCoA appearance: same point shape, sizes, colors, ggrepel,
# axis-label formatting, and cowplot theme. Only the ellipses are new.
pcoa_plot <- ggplot(pcoa_scores, aes(x = PCoA1, y = PCoA2)) +
  geom_hline(yintercept = 0, color = "grey90", linewidth = 0.5) +
  geom_vline(xintercept = 0, color = "grey90", linewidth = 0.5) +
  geom_polygon(
    data = pcoa_ellipses,
    aes(x = PCoA1, y = PCoA2, group = site, fill = site),
    inherit.aes = FALSE,
    alpha = 0.10,
    color = NA,
    show.legend = FALSE
  ) +
  geom_path(
    data = pcoa_ellipses,
    aes(x = PCoA1, y = PCoA2, group = site, color = site),
    inherit.aes = FALSE,
    linewidth = 0.7,
    show.legend = FALSE
  ) +
  geom_point(
    aes(fill = site),
    shape = 21,
    size = 4.2,
    stroke = 0.6,
    color = "white"
  ) +
  ggrepel::geom_text_repel(
    aes(label = pond_label, color = site),
    seed = 20260724,
    min.segment.length = 0,
    size = 3.3,
    # Labels pushed clear of the filled points (point size 4.2):
    # point.padding keeps text away from every point, box.padding and
    # force spread labels apart; short grey leader lines connect them.
    box.padding = 0.8,
    point.padding = unit(4, "mm"),
    force = 3,
    force_pull = 0.5,
    segment.color = "grey60",
    segment.size = 0.3,
    # White halo so labels stay readable over the ellipse fill and outline.
    bg.color = "white",
    bg.r = 0.2,
    fontface = "bold",
    max.overlaps = Inf,
    show.legend = FALSE
  ) +
  scale_fill_manual(values = site_colors, name = NULL) +
  scale_color_manual(values = site_colors, guide = "none") +
  coord_equal(
    xlim = x_limits,
    ylim = y_limits,
    expand = FALSE,
    clip = "off"
  ) +
  labs(
    x = paste0(
      "PCoA 1 (",
      scales::number(pcoa_axis_variance_percent[[1L]], accuracy = 0.1),
      "%)"
    ),
    y = paste0(
      "PCoA 2 (",
      scales::number(pcoa_axis_variance_percent[[2L]], accuracy = 0.1),
      "%)"
    )
  ) +
  theme_wildlife() +
  theme(panel.grid.minor = element_blank())

# ---------------------------------------------------------------------------
# Combine panels, using the original figure dimensions and cowplot layout
# ---------------------------------------------------------------------------

pcoa_legend <- cowplot::get_legend(
  pcoa_plot +
    theme(
      legend.position = "bottom",
      legend.direction = "horizontal",
      legend.justification = "center"
    )
)

figure_2_panels <- cowplot::plot_grid(
  cluster_plot + theme(legend.position = "none", aspect.ratio = 1),
  pcoa_plot + theme(legend.position = "none", aspect.ratio = 1),
  labels = c("A", "B"),
  label_fontface = "bold",
  ncol = 2,
  rel_widths = c(1, 1),
  align = "hv",
  axis = "tblr"
)

figure_2 <- cowplot::plot_grid(
  figure_2_panels,
  pcoa_legend,
  ncol = 1,
  rel_heights = c(1, 0.14)
)

save_figure(figure_2, "figure_2_cluster_and_pcoa", 11.8, 6.2)

# ---------------------------------------------------------------------------
# Figure 3: species-by-pond heat map and hierarchical clustering
# ---------------------------------------------------------------------------

pond_site_annotation <- data.frame(
  Site = factor(pond_metadata$site, levels = c("Urban-edge", "Rural")),
  row.names = pond_metadata$pond
)

maximum_heatmap_count <- max(taxon_pond_table)
heatmap_count_breaks <- unique(c(0, 1, 3, 10, maximum_heatmap_count))
heatmap_count_breaks <- heatmap_count_breaks[
  heatmap_count_breaks <= maximum_heatmap_count
]

species_heatmap_colors <- grDevices::colorRampPalette(
  c("#F7F7F7", "#D8DAEB", "#998EC3", "#542788")
)(100)

species_heatmap_scale_breaks <- seq(
  0,
  log2(maximum_heatmap_count + 1),
  length.out = length(species_heatmap_colors) + 1L
)

species_heatmap <- pheatmap::pheatmap(
  mat = log2(taxon_pond_table + 1),
  color = species_heatmap_colors,
  breaks = species_heatmap_scale_breaks,
  scale = "none",
  cluster_rows = species_cluster,
  cluster_cols = pond_cluster,
  labels_row = observed_taxa$common_name[
    match(rownames(taxon_pond_table), observed_taxa$code)
  ],
  labels_col = unname(pond_labels[colnames(taxon_pond_table)]),
  annotation_col = pond_site_annotation[
    colnames(taxon_pond_table),
    ,
    drop = FALSE
  ],
  annotation_colors = list(Site = site_colors),
  annotation_names_col = FALSE,
  annotation_legend = FALSE,  # Site key drawn below instead (it overlapped the colour bar)
  show_rownames = TRUE,
  show_colnames = TRUE,
  border_color = "white",
  legend_breaks = log2(heatmap_count_breaks + 1),
  legend_labels = as.character(heatmap_count_breaks),
  treeheight_row = 70,
  treeheight_col = 45,
  fontsize = 9,
  fontsize_row = 6.4,
  fontsize_col = 8.5,
  angle_col = "45",
  silent = TRUE
)

figure_3 <- cowplot::plot_grid(
  cowplot::ggdraw() + cowplot::draw_grob(species_heatmap$gtable),
  pcoa_legend,
  ncol = 1,
  rel_heights = c(1, 0.04)
)

save_figure(figure_3, "figure_3_species_by_pond_heatmap", 9.0, 10.5)

# ---------------------------------------------------------------------------
# Figure 4: bird Hill diversity and ecological-group richness
# ---------------------------------------------------------------------------

bird_hill_plot_data <- bird_alpha_by_pond |>
  select(pond, site, hill_q0, hill_q1, hill_q2) |>
  pivot_longer(
    cols = starts_with("hill_q"),
    names_to = "order",
    values_to = "effective_taxa"
  ) |>
  mutate(
    pond = factor(pond, levels = rev(pond_levels)),
    order = factor(
      order,
      levels = c("hill_q0", "hill_q1", "hill_q2"),
      labels = c(
        "Richness (q = 0)",
        "exp(Shannon) (q = 1)",
        "Inverse Simpson (q = 2)"
      )
    )
  )

bird_diversity_panel <- ggplot(
  bird_hill_plot_data,
  aes(x = effective_taxa, y = pond, group = order)
) +
  geom_col(
    aes(fill = site, alpha = order),
    position = position_dodge2(
      width = 0.82,
      preserve = "single",
      padding = 0.08
    ),
    width = 0.72,
    orientation = "y",
    color = "white",
    linewidth = 0.25
  ) +
  geom_text(
    aes(label = scales::number(effective_taxa, accuracy = 0.1)),
    position = position_dodge2(
      width = 0.82,
      preserve = "single",
      padding = 0.08
    ),
    hjust = -0.22,
    size = 3.0,
    color = "grey20",
    show.legend = FALSE
  ) +
  scale_fill_manual(values = site_colors, guide = "none") +
  scale_alpha_manual(
    values = c(
      "Richness (q = 0)" = 0.38,
      "exp(Shannon) (q = 1)" = 0.68,
      "Inverse Simpson (q = 2)" = 1
    ),
    name = NULL,
    guide = guide_legend(
      nrow = 1,
      byrow = TRUE,
      override.aes = list(fill = "grey30", color = NA)
    )
  ) +
  scale_x_continuous(
    breaks = scales::breaks_pretty(n = 5),
    expand = expansion(mult = c(0, 0.14))
  ) +
  scale_y_discrete(labels = pond_labels) +
  labs(x = "Effective number of bird taxa", y = NULL) +
  theme(
    panel.grid.major.y = element_blank(),
    panel.grid.minor = element_blank(),
    legend.position = "bottom",
    legend.direction = "horizontal"
  )

bird_group_plot_data <- bird_group_richness |>
  mutate(
    pond = factor(pond, levels = rev(pond_levels)),
    ecological_group = factor(
      ecological_group,
      levels = bird_group_levels,
      labels = c(
        "Perching birds",
        "Raptors & vultures",
        "Wading birds & waterfowl",
        "Ground/open-country"
      )
    )
  )

bird_richness_totals <- bird_group_plot_data |>
  group_by(pond) |>
  summarise(total_richness = sum(observed_richness), .groups = "drop")

bird_group_colors <- c(
  "Perching birds" = "#56B4E9",
  "Raptors & vultures" = "#CC79A7",
  "Wading birds & waterfowl" = "#009E73",
  "Ground/open-country" = "#E69F00"
)

bird_group_panel <- ggplot(
  bird_group_plot_data,
  aes(x = observed_richness, y = pond, fill = ecological_group)
) +
  geom_col(width = 0.72, color = "white", linewidth = 0.25) +
  geom_text(
    data = bird_richness_totals,
    aes(x = total_richness, y = pond, label = total_richness),
    inherit.aes = FALSE,
    hjust = -0.35,
    size = 3.0,
    color = "grey25"
  ) +
  scale_fill_manual(values = bird_group_colors, name = NULL, drop = FALSE) +
  scale_x_continuous(
    breaks = scales::breaks_pretty(n = 5),
    expand = expansion(mult = c(0, 0.15))
  ) +
  scale_y_discrete(labels = pond_labels) +
  labs(x = "Observed bird richness", y = NULL) +
  guides(fill = guide_legend(nrow = 2, byrow = TRUE)) +
  theme(
    panel.grid.major.y = element_blank(),
    panel.grid.minor = element_blank(),
    legend.position = "bottom",
    legend.direction = "horizontal",
    legend.text = element_text(size = 8.5)
  )

figure_4 <- cowplot::plot_grid(
  bird_diversity_panel,
  bird_group_panel,
  labels = c("A", "B"),
  label_fontface = "bold",
  ncol = 2,
  rel_widths = c(1.05, 1),
  align = "hv",
  axis = "tblr"
)

save_figure(figure_4, "figure_4_bird_diversity_and_groups", 11.8, 6.0)

# ---------------------------------------------------------------------------
# Figure 5: classified bat-call totals for the two L ponds
# ---------------------------------------------------------------------------

bat_order <- bat_calls |>
  arrange(periurban_l) |>
  pull(species_label)

bat_plot_wide <- bat_calls |>
  mutate(species_label = factor(species_label, levels = bat_order))

bat_plot_long <- bat_plot_wide |>
  select(species_label, rural_l, periurban_l) |>
  pivot_longer(
    cols = c(rural_l, periurban_l),
    names_to = "site",
    values_to = "classified_calls"
  ) |>
  mutate(
    site = factor(
      site,
      levels = c("periurban_l", "rural_l"),
      labels = c("Urban-edge", "Rural")
    )
  ) |>
  group_by(species_label) |>
  mutate(
    tied = n_distinct(classified_calls) == 1L,
    y_pos = as.numeric(species_label) +
      ifelse(tied, ifelse(site == "Urban-edge", 0.12, -0.12), 0)
  ) |>
  ungroup()

figure_5 <- ggplot() +
  geom_segment(
    data = bat_plot_wide,
    aes(
      x = rural_l,
      xend = periurban_l,
      y = as.numeric(species_label),
      yend = as.numeric(species_label)
    ),
    linewidth = 1.2,
    color = "grey80"
  ) +
  geom_point(
    data = bat_plot_long,
    aes(x = classified_calls, y = y_pos, color = site),
    size = 3.3
  ) +
  scale_y_continuous(
    breaks = seq_along(levels(bat_plot_wide$species_label)),
    labels = levels(bat_plot_wide$species_label),
    expand = expansion(add = 0.6)
  ) +
  scale_color_manual(values = site_colors, name = NULL) +
  scale_x_continuous(
    breaks = scales::breaks_pretty(n = 6),
    expand = expansion(mult = c(0.01, 0.08))
  ) +
  labs(x = "Classified bat calls", y = NULL) +
  theme(
    panel.grid.major.y = element_blank(),
    panel.grid.minor = element_blank(),
    legend.position = "right"
  )

save_figure(figure_5, "figure_5_bat_calls", 8.8, 5.0)

# ---------------------------------------------------------------------------
# Export only manuscript-relevant tables and source data
# ---------------------------------------------------------------------------

write_csv(
  observed_taxa |>
    select(code, common_name, group, all_of(pond_levels), total),
  file.path(table_dir, "table_1_taxon_counts_by_pond.csv")
)

write_csv(
  alpha_by_pond |>
    transmute(
      pond = pond_label,
      table_records,
      q0_observed_richness = hill_q0,
      q1_exp_shannon = round(hill_q1, 1),
      q2_inverse_simpson = round(hill_q2, 1)
    ),
  file.path(table_dir, "table_2_pond_hill_diversity.csv")
)

write_csv(
  bat_calls |>
    select(code, common_name, rural_l, periurban_l),
  file.path(table_dir, "table_3_bat_calls.csv")
)

write_csv(site_summary, file.path(table_dir, "site_summary.csv"))
write_csv(
  taxonomic_class_by_site,
  file.path(table_dir, "birds_vs_mammals_reptiles_by_site.csv")
)
write_csv(
  species_occurrence,
  file.path(table_dir, "taxon_occurrence_by_site.csv")
)
write_csv(
  composition_table,
  file.path(table_dir, "table_4_relative_composition_percent.csv")
)
write_csv(
  as_tibble(bray_matrix, rownames = "pond"),
  file.path(table_dir, "figure_2_bray_curtis_matrix.csv")
)
write_csv(bray_pairs, file.path(table_dir, "bray_curtis_pairwise_summary.csv"))
write_csv(bray_summary, file.path(table_dir, "bray_curtis_results_summary.csv"))
write_csv(pcoa_scores, file.path(table_dir, "figure_2_pcoa_scores.csv"))
write_csv(pcoa_summary, file.path(table_dir, "figure_2_pcoa_summary.csv"))
write_csv(
  counts_long |>
    select(code, common_name, group, pond, pond_label, site, table_records),
  file.path(table_dir, "figure_3_heatmap_source.csv")
)
write_csv(
  bird_alpha_by_pond,
  file.path(table_dir, "figure_4_bird_diversity_source.csv")
)
write_csv(
  bird_group_richness,
  file.path(table_dir, "figure_4_bird_group_richness_source.csv")
)

shared_taxa <- sum(species_occurrence$occurrence_status == "Both properties")
periurban_only_taxa <- sum(
  species_occurrence$occurrence_status == "Urban-edge only"
)
rural_only_taxa <- sum(species_occurrence$occurrence_status == "Rural only")


message("")
message("Manuscript analysis complete.")
message("Observed taxa: ", nrow(observed_taxa))
message("Grand total of table records: ", sum(community))
message("Figures: ", normalizePath(figure_dir, mustWork = TRUE))
message("Tables:  ", normalizePath(table_dir, mustWork = TRUE))