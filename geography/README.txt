STOCK POND LANDSCAPE CONTEXT — supplemental geographic analysis
Prepared 20 December 2026. Geographic context used in revised Figure 1.

INPUTS AND SCOPE
The two locations are the property reference coordinates given in Section 2.1
of the manuscript, not the positions of the six individual ponds and not
surveyed property-boundary polygons. The field study ran April 2014–June 2015.
All calculations are descriptive at property level (two independent landscape
locations); no statistical tests of distance or land cover against wildlife records.

Coordinate reference system: WGS 84 / UTM zone 14N, EPSG:32614 (metres).
Peri-urban: 29°18'10"N, 98°31'06"W
Rural:      29°15'32"N, 98°42'29"W
Straight-line separation: 19.06 km. The original approximately 21 km is not the
straight-line distance calculated from these coordinates; its original basis
is unknown.

Census boundary
U.S. Census Bureau, TIGERweb, Census 2010 Urbanized Areas, San Antonio TX
GEOID 78580. Original query returned a single MultiPolygon. Distances are
minimum Euclidean point-to-polygon distances in UTM, not to city limits, the
city centre, any built land, or the urbanized area of another settlement.
Both reported property points are outside this dated Census boundary.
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

Aerial imagery
USDA National Agriculture Imagery Program (NAIP), 2014, Texas Geographic
Information Office. Source nominal 1-m imagery, exported in natural color at
20 m for regional display, 2400 x 2300 pixels, in the same UTM projection.
https://imagery.geographic.texas.gov/server/rest/services/NAIP/NAIP14_NCCIR_1m/ImageServer
Extent UTM metres: xmin=516000 ymin=3226000 xmax=564000 ymax=3272000.
The regional aerial map provides the revised Figure 1A; the original property
photographs and pond maps are retained as panels B and C. Dashed circles indicate 5-km radii, not property boundaries.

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
Python dependencies: numpy, requests, GDAL (osgeo), pyproj, matplotlib, Pillow.
Run python analyze_geo.py; python analyze_impervious.py.
No network needed for calculations using the supplied source files.

Revision note: Figure 1A's locator includes the 2014 U.S. Census cartographic
state boundaries (20m; EPSG:5070 projected GeoJSON). Source:
https://www.census.gov/geographies/mapping-files/2014/geo/carto-boundary-file.html
The final manuscript incorporates the new numerical results and regional map.
From the repository root, run:
  python geography/plot_figure1_regional.py figures/figure_1_regional.pdf
  python geography/relabel_figure1.py
The latter regenerates panels B/C from the original site-panel JPGs; the
revised manuscript displays B and C at the same height. Requires Pillow
and reportlab in addition to the dependencies listed above.
See impervious_README.txt for the fractional impervious surface analysis.
