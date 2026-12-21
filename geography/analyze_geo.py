"""Retrieve and summarize 2014 Annual NLCD at reported study-property points.
Run with Python 3 plus requests, pyproj, numpy, and GDAL Python bindings.
"""
import csv, json, math
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import requests
from osgeo import gdal, ogr, osr
from pyproj import Transformer
gdal.UseExceptions()
root=Path(__file__).resolve().parent
sites=[dict(site='Peri-urban',latitude=29+18/60+10/3600,longitude=-(98+31/60+6/3600)),dict(site='Rural',latitude=29+15/60+32/3600,longitude=-(98+42/60+29/3600))]
trans=Transformer.from_crs(4326,32614,always_xy=True)
url='https://di-nlcd.img.arcgis.com/arcgis/rest/services/USA_NLCD_Annual_LandCover/ImageServer'
labels={11:'Open water',12:'Perennial ice/snow',21:'Developed, open space',22:'Developed, low intensity',23:'Developed, medium intensity',24:'Developed, high intensity',31:'Barren land',41:'Deciduous forest',42:'Evergreen forest',43:'Mixed forest',52:'Shrub/scrub',71:'Grassland/herbaceous',81:'Pasture/hay',82:'Cultivated crops',90:'Woody wetlands',95:'Emergent herbaceous wetlands'}
for s in sites:
 s['easting_m'],s['northing_m']=trans.transform(s['longitude'],s['latitude'])
srs=osr.SpatialReference();srs.ImportFromEPSG(32614);srs.SetAxisMappingStrategy(osr.OAMS_TRADITIONAL_GIS_ORDER)
ds=ogr.Open(str(root/'census_2010_san_antonio.geojson'))
feat=ds.GetLayer(0).GetNextFeature();geom=feat.GetGeometryRef().Clone();geom.TransformTo(srs);geom=geom.MakeValid()
boundary=geom.Boundary()
for s in sites:
 p=ogr.Geometry(ogr.wkbPoint);p.AddPoint_2D(s['easting_m'],s['northing_m'])
 s['inside_2010_urbanized_area']=bool(geom.Contains(p))
 s['distance_to_urban_boundary_km']=boundary.Distance(p)/1000
 s['distance_to_urbanized_area_km']=geom.Distance(p)/1000
print(json.dumps(sites,indent=2),flush=True)
print('Separation (km)',math.hypot(sites[0]['easting_m']-sites[1]['easting_m'],sites[0]['northing_m']-sites[1]['northing_m'])/1000,flush=True)
# Lock the exact queried 2014 raster, verify raster ID and year in locally retained metadata.
item=json.loads((root/'nlcd_2014_query.json').read_text())['features'][0]['attributes'];assert item['Year']==2014
def retrieve(s):
 x,y=s['easting_m'],s['northing_m']
 b=[30*math.floor((x-5500)/30),30*math.floor((y-5500)/30),30*math.ceil((x+5500)/30),30*math.ceil((y+5500)/30)]
 w,h=round((b[2]-b[0])/30),round((b[3]-b[1])/30)
 params={'f':'image','bbox':','.join(map(str,b)),'bboxSR':32614,'imageSR':32614,'size':f'{w},{h}','format':'tiff','pixelType':'U8','interpolation':'RSP_NearestNeighbor','mosaicRule':json.dumps({'mosaicMethod':'esriMosaicLockRaster','lockRasterIds':[item['OBJECTID']]}),'renderingRule':json.dumps({'rasterFunction':'None'})}
 path=root/f"nlcd_2014_{s['site'].lower().replace('-','_')}.tif"
 if not path.exists():
  r=requests.get(url+'/exportImage',params=params,timeout=120);r.raise_for_status();path.write_bytes(r.content)
  print(path.name,r.status_code,len(r.content),flush=True)
 ds=gdal.Open(str(path));assert ds.RasterCount==1
 gt=ds.GetGeoTransform();assert abs(gt[1]-30)<1e-6 and abs(gt[5]+30)<1e-6 and gt[2]==0 and gt[4]==0
 ar=ds.ReadAsArray();assert set(np.unique(ar)).issubset(set(labels)|{0,255})
 xx=gt[0]+(np.arange(ar.shape[1])+.5)*gt[1];yy=gt[3]+(np.arange(ar.shape[0])+.5)*gt[5]
 dist=np.hypot(xx[None,:]-x,yy[:,None]-y)
 rows=[];classes=[]
 for k in [1,3,5]:
  sel=ar[dist<=k*1000];valid=sel[np.isin(sel,list(labels))]
  assert len(valid)==len(sel) and len(sel)>0
  counts={v:int(np.count_nonzero(valid==v)) for v in labels}
  def pc(*keys):return 100*sum(counts[v] for v in keys)/len(valid)
  row={'site':s['site'],'radius_km':k,'pixel_count':len(valid),'sampled_area_km2':len(valid)*900/1e6,'developed_all_pct':pc(21,22,23,24),'developed_low_to_high_pct':pc(22,23,24),'developed_medium_high_pct':pc(23,24),'cultivated_crops_pct':pc(82),'pasture_hay_pct':pc(81),'shrub_scrub_pct':pc(52),'grassland_pct':pc(71),'forest_pct':pc(41,42,43),'water_wetlands_pct':pc(11,90,95),'barren_ice_pct':pc(12,31)}
  rows.append(row)
  for v,n in counts.items():classes.append({'site':s['site'],'radius_km':k,'nlcd_class':v,'land_cover':labels[v],'pixel_count':n,'percent':100*n/len(valid)})
 return rows,classes,params
with ThreadPoolExecutor() as ex: results=list(ex.map(retrieve,sites))
summary=[r for x in results for r in x[0]]; classes=[r for x in results for r in x[1]]
def writecsv(name,rows):
 with open(root/name,'w',newline='') as f:
  w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
writecsv('site_geography.csv',sites);writecsv('landcover_summary.csv',summary);writecsv('landcover_all_classes.csv',classes)
# Census geometry in UTM for figure plotting.
(root/'urban_boundary_utm.json').write_text(geom.ExportToJson())
(root/'analysis_metadata.json').write_text(json.dumps({'site_coordinates':sites,'separation_km':math.hypot(sites[0]['easting_m']-sites[1]['easting_m'],sites[0]['northing_m']-sites[1]['northing_m'])/1000,'map_extent_utm':[516000,3226000,564000,3272000],'nlcd_item':item,'nlcd_endpoint':url,'nlcd_export_params':[x[2] for x in results]},indent=2))
print(*summary,sep='\n')
