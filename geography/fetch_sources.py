"""Optional download of source imagery, boundary and metadata (raw files are supplied).
Run with Python requests. Analyze_geo.py fetches the two NLCD GeoTIFF clips if absent.
"""
from pathlib import Path
import json
import requests
root=Path(__file__).resolve().parent
census='https://tigerweb.geo.census.gov/arcgis/rest/services/Census2020/Urban/MapServer/3/query'
naip='https://imagery.geographic.texas.gov/server/rest/services/NAIP/NAIP14_NCCIR_1m/ImageServer/exportImage'
nlcd='https://di-nlcd.img.arcgis.com/arcgis/rest/services/USA_NLCD_Annual_LandCover/ImageServer'
def get(url,params,file):
 r=requests.get(url,params=params,timeout=120);r.raise_for_status()
 (root/file).write_bytes(r.content)
 print(file, len(r.content))
get(census,{'f':'geojson','where':"BASENAME LIKE 'San Antonio%'",'outFields':'BASENAME,GEOID,NAME','returnGeometry':'true','outSR':'4326'},'census_2010_san_antonio.geojson')
get(naip,{'f':'image','bbox':'516000,3226000,564000,3272000','bboxSR':32614,'imageSR':32614,'size':'2400,2300','format':'jpg','compressionQuality':95,'bandIds':'0,1,2','interpolation':'RSP_BilinearInterpolation'},'naip_2014_regional.jpg')
get(nlcd,{'f':'pjson'},'nlcd_esri_metadata.json')
get(nlcd+'/query',{'f':'json','where':'Year = 2014','outFields':'OBJECTID,Name,Year,Version,Category','returnGeometry':'false'},'nlcd_2014_query.json')
