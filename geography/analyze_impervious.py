"""2014 NLCD fractional impervious surface: mean percentage within geographic buffers.
Run in the supplied data directory, with Python 3, numpy, GDAL, requests.
"""
import json, csv
from pathlib import Path
import numpy as np
from osgeo import gdal
import requests
from concurrent.futures import ThreadPoolExecutor
gdal.UseExceptions()
root=Path(__file__).resolve().parent
meta=json.loads((root/'analysis_metadata.json').read_text())
query=json.loads((root/'impervious_2014_query.json').read_text())
item=query['features'][0]['attributes']
assert item['Year']==2014 and 'FctImp' in item['Name']
endpoint='https://di-nlcd.img.arcgis.com/arcgis/rest/services/USA_NLCD_Annual_LandCover_Fractional_Impervious_Surface/ImageServer'
def analyze(args):
 s,params=args
 params=params.copy()
 params['mosaicRule']=json.dumps({'mosaicMethod':'esriMosaicLockRaster','lockRasterIds':[item['OBJECTID']]})
 name=s['site'].lower().replace('-','_')
 path=root/f'impervious_2014_{name}.tif'
 if not path.exists():
  r=requests.get(endpoint+'/exportImage',params=params,timeout=120);r.raise_for_status()
  path.write_bytes(r.content)
 ds=gdal.Open(str(path));assert ds.RasterCount==1
 ar=ds.ReadAsArray();gt=ds.GetGeoTransform()
 assert abs(gt[1]-30)<1e-6 and abs(gt[5]+30)<1e-6 and gt[2]==gt[4]==0
 assert ds.GetSpatialRef().GetAuthorityCode(None)=='32614'
 print(s['site'], 'range',ar.min(),ar.max(),'nodata',ds.GetRasterBand(1).GetNoDataValue(), 'grid',gt,ar.shape,flush=True)
 xx=gt[0]+(np.arange(ar.shape[1])+.5)*gt[1];yy=gt[3]+(np.arange(ar.shape[0])+.5)*gt[5]
 dist=np.hypot(xx[None,:]-s['easting_m'],yy[:,None]-s['northing_m'])
 rows=[]
 for k in (1,3,5):
  sel=ar[dist<=k*1000]
  valid=sel[(sel>=0)&(sel<=100)]
  assert len(valid)==len(sel), 'Invalid or missing pixels in buffer'
  rows.append({'site':s['site'],'radius_km':k,'pixels':len(valid),'buffer_sampled_area_km2':len(valid)*.0009,'mean_impervious_pct':float(valid.mean()),'impervious_surface_km2':float(valid.sum()/100*.0009)})
 return rows,params
with ThreadPoolExecutor() as ex: res=list(ex.map(analyze,zip(meta['site_coordinates'],meta['nlcd_export_params'])))
rows=[row for r,_ in res for row in r]
old={(r['site'],int(r['radius_km'])):r for r in csv.DictReader(open(root/'landcover_summary.csv'))}
for row in rows:
 compare=old[row['site'],row['radius_km']]
 assert row['pixels']==int(compare['pixel_count'])
 row['developed_landcover_pct']=float(compare['developed_all_pct'])
 print(row,flush=True)
with open(root/'impervious_summary.csv','w',newline='') as f:
 w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
(root/'impervious_analysis_metadata.json').write_text(json.dumps({'source':endpoint,'item':item,'export_parameters':[p for _,p in res]},indent=2))
