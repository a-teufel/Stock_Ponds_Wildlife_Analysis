# Stock Ponds Wildlife Analysis
 
Figures, tables, and input associated with the manuscript *Ecological Value of
Stock Ponds at the Urban Edge and in Rural Rangeland of South Texas*. Updated to
match the revised manuscript.
 
The two study properties are labelled **Urban-edge** (abandoned cropland near
San Antonio's urban edge) and **Rural** (ranch farther from the urban edge).
Earlier versions called the first property "Peri-urban". The internal
identifiers in the code and data (e.g. `PUSP`, `periurban_ponds`, the
`Peri-urban` site key in `geography/`) keep the old names so existing inputs
still work; only displayed labels changed.
 
## Wildlife analysis (R)
 
Use the existing `PeriubranRural pond wildlife manuscript data.xlsx` in the
repository root. Install the packages listed at the top of the R script, then run:
 
```sh
Rscript Stock_Pond_Manuscript_Analysis.R "PeriubranRural pond wildlife manuscript data.xlsx" .
```
 
The final argument writes outputs into this repository's `figures/` and
`tables/` directories. Omit it to write to `stock_pond_manuscript_output/`
instead. The script also accepts a normalized CSV as described in its comments.
 
| Manuscript item | Analysis output |
|---|---|
| Table 1 | Taxon counts by pond |
| Table 2 | Pond Hill diversity |
| Table 3 | Bat-call counts |
| Table 4 | Relative contributions of the eight most abundant taxa and Other (%) |
| Figure 2 | Average-linkage Bray–Curtis clustering and Lingoes-corrected PCoA with descriptive property ellipses |
| Figure 3 | Species-by-pond clustered heat map |
| Figure 4 | Bird Hill diversity and ecological-group richness |
| Figure 5 | Bat-call totals |
 
The revised analysis retains the original R plot theme and colors. Figure 2
replaces the old dissimilarity heat map + PCoA figure; the Bray–Curtis distance
matrix is still exported as source data. The old relative-composition plot has
been replaced by Table 4. Figure outputs are named by the revised manuscript
number. The calculations behind Figures 3–5 are unchanged; the only layout
changes are that the Figure 2B pond labels have a white halo for legibility,
the Figure 3 property key is drawn below the heat map (it previously overlapped
the colour bar), and tied values in Figure 5 (tricolored bat, 3 vs 3 calls) are
offset vertically so both points are visible.
 
The two properties each contain three ponds. The analysis is descriptive: the
PCoA ellipses are not confidence regions, the ponds are not independent
replicates of property-level urbanization, and the counts do not correct for
unknown effort or detectability.
 
## Landscape context (Figure 1)
 
The `geography/` directory includes the historical source data, source
metadata, calculated results, original site-panel images, and Python scripts.
The geographic calculations use the reported property coordinates, the 2010
Census urbanized-area boundary, and 2014 USGS Annual NLCD land cover and
fractional impervious surface. The regional panel uses 2014 USDA NAIP imagery
and 2014 Census state boundaries.
 
See [geography/README.txt](geography/README.txt) and
[geography/impervious_README.txt](geography/impervious_README.txt) for full
sources, methods, and analysis details.
 
## Peri-urban band (Supplementary Material S1)
 
`geography/peri_urban_band.py` delimits San Antonio's peri-urban band following
MacGregor-Fors (2010, *Ecological Research* 25:883–887) and classifies each
property as intra-urban, peri-urban, or extra-urban:
 
1. **City polygon.** A 30-m pixel is urban when more than 50% of the land within
   500 m is developed (NLCD classes 22–24; classes 21–24 as a sensitivity
   check). Strips narrower than ~600 m are removed, the largest contiguous area
   is kept, and holes are filled. The 2010 Census urbanized area (main body
   only) is run as an alternative city polygon.
2. **Smoothed polygon.** Apexes of urban growth projections are joined to their
   neighbours; each run uses a minimum projection size of 0.5, 1, and 2 km.
3. **Indentation depths.** The farthest perpendicular distance in each
   indentation between adjacent apexes is recorded.
4. **Band.** Width = upper bound of the 95% CI of those depths; the band is
   drawn inward from the smoothed polygon.
 
The analysis year is set at the top of the script (`YEAR = 2014`; the revised
manuscript also uses `2015`), or passed as an argument. The urban-density
settings (`WINDOW_M`, `URBAN_SHARE`, `CORRIDOR_M`) are also at the top. On the
first run for a year the script downloads that year's NLCD land cover for the
San Antonio area (internet access required) and caches it as
`nlcd_<YEAR>_san_antonio.tif`; later runs reuse the file. Outputs, written to
`geography/`:
 
| File | Contents |
|---|---|
| `peri_urban_band_results_<YEAR>.csv` | Band width and each property's zone and distances, for every city polygon and projection size (Table S1) |
| `peri_urban_band_figure_<YEAR>.png` | Maps of every run (Figures S1 and S2) |
| `city_polygons_<YEAR>.geojson` | The city polygons used (WGS 84) |
 
In all land-cover runs for 2014 and 2015 both properties are extra-urban; the
urban-edge property lies ~1.9 km from the 2014 urban edge and 1.2–1.5 km beyond
the peri-urban band, and the rural property ~11 km from the urban edge.
 
## Running the geography scripts
 
For an environment with all required Python dependencies, e.g. conda/mamba:
 
```sh
conda create -n stock-pond-geo -c conda-forge python gdal pyproj numpy scipy shapely rasterio requests matplotlib pillow reportlab
conda activate stock-pond-geo
python geography/analyze_geo.py
python geography/analyze_impervious.py
python geography/peri_urban_band.py 2014
python geography/peri_urban_band.py 2015
python geography/plot_figure1_regional.py figures/figure_1_regional.pdf
python geography/relabel_figure1.py
```
 
All data needed by `analyze_geo.py`, `analyze_impervious.py`,
`plot_figure1_regional.py`, and `relabel_figure1.py` are included; these do not
require downloads. `peri_urban_band.py` downloads NLCD land cover on its first
run for each year (see above). Run it before `plot_figure1_regional.py`: when
`geography/city_polygons_2014.geojson` exists, the regional panel also draws the
2014 urban edge (NLCD classes 22–24); without it, the panel is drawn as before.
 
The revised paper displays the resulting regional panel (A) above the original
property panels (B and C), with B/C at equal height. The three publication
panels are provided separately in `figures/`.
 
## Updating existing output files
 
Use the revised figure and table filenames generated by the R script above.
Once the revised output has been regenerated, the following older plot stems
are superseded: `figure_4_relative_composition`,
`figure_5_bray_curtis_and_pcoa`, `figure_6_species_by_pond_heatmap`,
`figure_7_bird_diversity_and_groups`, and `figure_8_bat_calls`.
The corresponding old-numbered source CSVs are superseded as well.
Remove only the superseded files if desired; the workbook is unchanged.
 