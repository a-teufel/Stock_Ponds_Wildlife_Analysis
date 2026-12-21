2014 FRACTIONAL IMPERVIOUS SURFACE — Stock pond study
Calculated December 20, 2026.

Source: USGS Annual NLCD Collection 1.0 Fractional Impervious Surface, year
2014, accessed via Esri imagery service:
https://di-nlcd.img.arcgis.com/arcgis/rest/services/USA_NLCD_Annual_LandCover_Fractional_Impervious_Surface/ImageServer
Raster name: Annual_NLCD_FctImp_2014_CU_C1V0; object ID 30.
USGS product documentation:
https://www.usgs.gov/centers/eros/science/annual-nlcd-fractional-impervious-surface
U.S. Geological Survey (USGS), 2024, Annual NLCD Collection 1 Science
Products: U.S. Geological Survey data release, https://doi.org/10.5066/P94UXNTS

The 30 m raster product estimates percent surface covered by constructed
materials, rather than the broader developed land-cover class. Exports are
aligned exactly to the prior land-cover analysis in WGS 84 / UTM zone 14N
(EPSG:32614), at 30 m using nearest-neighbor interpolation. We included all
valid pixel centers within 1, 3 and 5 km radii of each published property
reference coordinate, and computed the arithmetic mean of pixel percent
impervious values (0–100), an area-weighted percentage because all pixels
have equal projected area. No invalid pixels occurred in the buffers.
Equivalent impervious area equals the sum of pixel fractional cover times
900 square metres per pixel. The buffers are post hoc descriptive landscape
scales, not independent samples. Two property coordinates do not support
an inferential test of the effect of urbanization. Values are remotely
sensed estimates, not a direct ground survey. These descriptive results are reported in the revised manuscript.

impervious_summary.csv: mean impervious surface percent and equivalent
impervious area alongside the previously computed developed land-cover percent.
impervious_2014_*.tif: categorical-percentage source clips.
impervious_2014_query.json and impervious_service_metadata.json: service metadata.
impervious_analysis_metadata.json: exact 2014 raster/export parameters.
analysis_metadata.json and landcover_summary.csv: input from prior geographic analysis.
analyze_impervious.py: reproduce output. Python dependencies: numpy, GDAL,
requests. Run python analyze_impervious.py in this folder. Raw clips included;
no network access required to rerun calculations.
