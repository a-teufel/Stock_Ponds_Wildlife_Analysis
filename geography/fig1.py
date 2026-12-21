"""Publication panel A: historical regional imagery, urban boundary, and property buffers.
Source data supplied in geographic analysis supplement, plus 2014 state locator data.
"""
import json, sys
from pathlib import Path
import numpy as np
import matplotlib.pyplot as plt
import matplotlib.patheffects as pe
from matplotlib.lines import Line2D
from matplotlib.patches import Circle, Polygon
from PIL import Image
root=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else root/'figure_1_regional.pdf'
meta=json.loads((root/'analysis_metadata.json').read_text())
geom=json.loads((root/'urban_boundary_utm.json').read_text())
polys=geom['coordinates'] if geom['type']=='MultiPolygon' else [geom['coordinates']]
west,south,east,north=meta['map_extent_utm']
plt.rcParams.update({'font.family':'DejaVu Sans','font.size':9,'pdf.fonttype':42})
# Figure aspect ratio based on regional extent. Leave a small legend strip.
fig=plt.figure(figsize=(7.1,5.0),facecolor='white')
ax=fig.add_axes([.012,.105,.976,.88])
ax.imshow(Image.open(root/'naip_2014_regional.jpg'),extent=[west,east,south,north],origin='upper')
for poly in polys:
 for ring in poly:
  xy=np.asarray(ring)
  ax.plot(xy[:,0],xy[:,1],color='#FAE35B',lw=1.0,zorder=2,path_effects=[pe.Stroke(linewidth=1.9,foreground='#25251c',alpha=.9),pe.Normal()])
site_col={'Peri-urban':'#0072B2','Rural':'#D55E00'}
site_label={'Peri-urban':'Urban-edge','Rural':'Rural'}  # display names used in the revised manuscript
halo=[pe.withStroke(linewidth=2.5,foreground='#151818')]
for s in meta['site_coordinates']:
 x,y=s['easting_m'],s['northing_m']
 ax.add_patch(Circle((x,y),5000,fill=False,ec='white',ls=(0,(4,4)),lw=1.25,zorder=3,path_effects=[pe.Stroke(linewidth=2.0,foreground='black',alpha=.7),pe.Normal()]))
 ax.scatter(x,y,s=54,c=site_col[s['site']],edgecolors='white',linewidth=1.1,zorder=5)
 ax.annotate(site_label[s['site']],(x,y),xytext=(0,-12),textcoords='offset points',ha='center',va='top',fontsize=11.2,color='white',weight='bold',zorder=6,path_effects=halo)
ax.text(550500,3253700,'San Antonio',color='white',weight='bold',fontsize=12,ha='center',zorder=7,path_effects=halo)
# North arrow and scale bar.
xmin,xmax,ymin,ymax=516000,564000,3228000,3261000
nx,ny=xmax-2000,ymax-5100
ax.annotate('',xy=(nx,ny+3100),xytext=(nx,ny),arrowprops=dict(arrowstyle='-|>',facecolor='white',edgecolor='white',lw=1.7,mutation_scale=14,path_effects=[pe.withStroke(linewidth=3,foreground='black')]),zorder=8)
ax.text(nx,ny+3500,'N',color='white',fontsize=10,weight='bold',ha='center',path_effects=halo)
sx,sy=xmin+2100,ymin+1600
ax.plot([sx,sx+10000],[sy,sy],color='white',lw=2.6,solid_capstyle='butt',zorder=8,path_effects=[pe.withStroke(linewidth=4.5,foreground='black')])
for d in [0,5000,10000]:
 ax.plot([sx+d,sx+d],[sy-165,sy+165],color='white',lw=1.2,zorder=9,path_effects=[pe.withStroke(linewidth=2.5,foreground='black')])
 ax.text(sx+d,sy+500,f'{d//1000}'+(' km' if d==10000 else ''),color='white',ha='center',va='bottom',fontsize=8.9,path_effects=halo)
ax.set(xlim=(xmin,xmax),ylim=(ymin,ymax),aspect='equal',xticks=[],yticks=[])
for spine in ax.spines.values():spine.set_linewidth(.65);spine.set_color('#222')
# Continental US inset using 2014 Census cartographic state boundaries.
inset=ax.inset_axes([.018,.65,.29,.32],zorder=12)
inset.set_facecolor('white')
states=json.loads((root/'us_states_2014_5070.geojson').read_text())['features']
for f in states:
 g=f['geometry']; polys2=g['coordinates'] if g['type']=='MultiPolygon' else [g['coordinates']]
 tex=f['properties']['STUSPS']=='TX'
 for p in polys2:
  inset.add_patch(Polygon(np.array(p[0])[:, :2],closed=True,fc='#b8c2ca' if not tex else '#5683a1',ec='#606a71',lw=.30))
inset.set(xlim=(-2520000,2320000),ylim=(150000,3300000),xticks=[],yticks=[],aspect='equal')
# San Antonio locator based on geographic study vicinity. Project manually using precomputed center.
# EPSG 5070 transformed from -98.5,29.42 (approximate metropolitan center).
inset.plot(-242621.0,708245.3,'o',color='#222222',ms=3.4,mec='white',mew=.55)
inset.text(-860000,110000,'Texas',ha='center',va='bottom',fontsize=7.4,color='#253c4b',weight='bold')
inset.text(-2300000,3160000,'USA',ha='left',va='top',fontsize=7.4,color='#202020',weight='bold')
for spine in inset.spines.values():spine.set_linewidth(.55);spine.set_color('#333')
handles=[Line2D([],[],color='#a38c00',lw=1.8,label='2010 urbanized-area boundary'),Line2D([],[],color='#404040',lw=1.3,ls=(0,(4,4)),label='5-km radius')]
fig.legend(handles=handles,loc='lower center',bbox_to_anchor=(.5,.018),ncol=2,frameon=False,fontsize=9,handlelength=2.5,columnspacing=2)
fig.savefig(out,dpi=300,facecolor='white')