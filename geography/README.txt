STOCK POND LANDSCAPE CONTEXT — supplemental geographic analysis
Prepared 20 December 2026; updated 21 December 2026 (urban-edge labels,
peri-urban band analysis). Geographic context used in revised Figure 1 and
Supplementary Material S1.

INPUTS AND SCOPE
The two locations are the property reference coordinates given in Section 2.1
of the manuscript, not the positions of the six individual ponds and not
surveyed property-boundary polygons. The field study ran April 2014–June 2015.
All calculations are descriptive at property level (two independent landscape
locations); no statistical tests of distance or land cover against wildlife records.

Coordinate reference system: WGS 84 / UTM zone 14N, EPSG:32614 (metres).
Urban-edge: 29°18'10"N, 98°31'06"W
Rural:      29°15'32"N, 98°42'29"W
Straight-line separation: 19.06 km. The original approximately 21 km is not the
straight-line distance calculated from these coordinates; its original basis
is unknown.

Labels: the revised manuscript calls the first property "Urban-edge"; earlier
versions called it "Peri-urban". Internal identifiers keep the old name so
existing inputs still work (the site key 'Peri-urban' in analyze_geo.py,
site_geography.csv and analysis_metadata.json, and the file names
nlcd_2014_peri_urban.tif and impervious_2014_peri_urban.tif). Plotted labels
use "Urban-edge".

Census boundary
U.S. Census Bureau, TIGERweb, Census 2010 Urbanized Areas, San Antonio TX
GEOID 78580. Original query returned a single MultiPolygon. Distances in
site_geography.csv are minimum Euclidean point-to-polygon distances in UTM,
not to city limits, the city centre, any built land, or the urbanized area of
another settlement. Both reported property points are outside this dated
Census boundary (1.62 and 5.62 km).
https://tigerweb.geo.census.gov/arcgis/rest/services/Census2020/Urban/MapServer/3
https://www.census.gov/programs-surveys/geography/about/faq/2010-urban-area-faq.html

Land cover
U.S. Geological Survey (USGS), 2024, Annual NLCD Collection 1 Science
Products: U.S. Geological Survey data release, https://doi.org/10.5066/P94UXNTS
2014 land cover, USGS Annual NLCD Collection 1.0, accessed via Esri ImageServer:
https://di-nlcd.img.arcgis.com/arcgis/rest/services/USA_NLCD_Annual_LandCover/ImageServer
The 2014 image is explicitly locked to object ID 30; metadata identifies
Annual_NLCD_LndCov_2014_CU_C1V0. The exported categorical clips have 30 m
square pixels in UTM, resampled with nearest-neighbor interpolation.
Each 1, 3 or 5 km radius circular buffer was centered on the reported property
coordinate. Pixel centers inside each radius were counted by class; all
selected pixels were valid. Percent cover = class count / valid count * 100.
Developed cover is classes 21–24 (including developed open space); it is not
equivalent to percent impervious surface. Classes 22–24 and 23–24 are also
reported for sensitivity. Buffer sizes were selected post hoc to describe
local vs. broader context, not predetermined ecological movement distances.
Results should not be extrapolated to other properties, ponds or urban gradients.

Peri-urban band (Supplementary Material S1)
peri_urban_band.py delimits San Antonio's peri-urban band following
MacGregor-Fors (2010, Ecological Research 25:883–887) and classifies each
property as intra-urban, peri-urban or extra-urban.
 1. City polygon: a 30-m pixel is urban when more than 50% of land within
    500 m is developed (NLCD classes 22–24 main run; 21–24 sensitivity),
    following the >50% built-cover criterion of MacGregor-Fors (2011).
    Strips narrower than ~600 m (300-m radius opening) are removed, the
    largest contiguous area is kept and holes are filled. The main body of
    the 2010 Census urbanized area is run as an alternative city polygon.
 2. Smoothed polygon: the boundary is sampled every 50 m; apexes of urban
    growth projections (local maxima of distance from the centroid standing
    out by at least the minimum projection size: 0.5, 1 and 2 km) are joined
    to their neighbours.
 3. The farthest perpendicular distance in each indentation between adjacent
    apexes is recorded.
 4. Band width = mean + t(0.975, n-1) * SE of those distances (upper 95% CI
    bound); the band is drawn inward from the smoothed polygon. Outside the
    smoothed polygon is extra-urban.
Land cover is downloaded for a rectangle 10 km beyond the Census boundary
from the same ImageServer, locked to the requested year (2014 and 2015 used).
Results: in all 12 land-cover runs both properties are extra-urban. The
urban-edge property is 1.84–1.95 km from the land-cover city polygon and
1.24–1.51 km beyond the band (band width 2.54–8.43 km); the rural property is
~11 km from the city polygon. With the Census polygon the urban-edge property
is extra-urban at 0.5 km and peri-urban at 1 and 2 km; the rural property is
extra-urban in every run. Distances to the Census main body (1.62 and 7.84 km)
differ from site_geography.csv for the rural property because detached
outlying parts of the urbanized area are excluded there.

Aerial imagery
USDA National Agriculture Imagery Program (NAIP), 2014, Texas Geographic
Information Office. Source nominal 1-m imagery, exported in natural color at
20 m for regional display, 2400 x 2300 pixels, in the same UTM projection.
https://imagery.geographic.texas.gov/server/rest/services/NAIP/NAIP14_NCCIR_1m/ImageServer
Extent UTM metres: xmin=516000 ymin=3226000 xmax=564000 ymax=3272000.
The regional aerial map provides the revised Figure 1A; the original property
photographs and pond maps are retained as panels B and C. Dashed circles
indicate 5-km radii, not property boundaries. When city_polygons_2014.geojson
is present, Figure 1A also shows the 2014 urban edge (NLCD classes 22–24,
dotted blue line).

FILES
site_geography.csv — reported coordinates, projected coordinates, boundary distances.
landcover_summary.csv — grouped percentages and buffer sample size.
landcover_all_classes.csv — full counts and percentages, including zero classes.
nlcd_2014_peri_urban.tif / nlcd_2014_rural.tif — actual categorical raster clips.
census_2010_san_antonio.geojson — Census boundary, longitude/latitude.
urban_boundary_utm.json — projected geometry for plotting.
naip_2014_regional.jpg — historical aerial source image.
naip_2014_regional.jgw, .prj — georeferencing for source image.
nlcd_2014_query.json, nlcd_esri_metadata.json, analysis_metadata.json — source metadata.
fetch_sources.py — optional recreation of original data downloads.
analyze_geo.py — reproduce calculations from included sources.
peri_urban_band.py — peri-urban band and property classification (S1).
  Outputs, per year: nlcd_<YEAR>_san_antonio.tif (cached land cover),
  peri_urban_band_results_<YEAR>.csv (Table S1),
  peri_urban_band_figure_<YEAR>.png (Figures S1 and S2),
  city_polygons_<YEAR>.geojson (city polygons used, WGS 84).
Python dependencies: numpy, requests, GDAL (osgeo), pyproj, matplotlib, Pillow;
peri_urban_band.py also needs scipy, shapely and rasterio.
Run python analyze_geo.py; python analyze_impervious.py.
No network needed for these calculations using the supplied source files.
Run python peri_urban_band.py 2014 and python peri_urban_band.py 2015 (or set
YEAR at the top of the script). The first run for each year downloads that
year's land cover (network needed); later runs reuse the cached file.

Revision note: Figure 1A's locator includes the 2014 U.S. Census cartographic
state boundaries (20m; EPSG:5070 projected GeoJSON). Source:
https://www.census.gov/geographies/mapping-files/2014/geo/carto-boundary-file.html
The final manuscript incorporates the new numerical results and regional map.
From the repository root, run:
  python geography/peri_urban_band.py 2014
  python geography/plot_figure1_regional.py figures/figure_1_regional.pdf
  python geography/relabel_figure1.py
Run peri_urban_band.py first so Figure 1A includes the 2014 urban edge. The
last command regenerates panels B/C from the original site-panel JPGs; the
revised manuscript displays B and C at the same height. Requires Pillow
and reportlab in addition to the dependencies listed above.
See impervious_README.txt for the fractional impervious surface analysis.