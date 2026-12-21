"""Peri-urban band of San Antonio following MacGregor-Fors (2010, Ecol. Res. 25:883-887).

Steps (as in the paper):
  1. Delimit the city polygon from up-to-date land cover (2014 Annual NLCD) or a map
     (2010 Census urbanized area, kept as a comparison).
  2. Build the 'smoothened city polygon' by joining the apex of each urban growth
     projection to its two neighbouring projections with straight lines.
  3. For every indentation between neighbouring projections, record the farthest
     perpendicular distance between that straight line and the city polygon.
  4. Band width = upper bound of the 95% CI of those distances (mean + t * SE).
     Shift the smoothened polygon inward by that width; the area between the two
     polygons is the peri-urban band. Outside the smoothened polygon is extra-urban.

The one judgement call is what counts as a growth projection. Apexes are local maxima
of distance from the city centroid along the boundary; a projection must stand out
by at least PROMINENCE_KM from the indentations on either side. Several values are
run and reported.

Delete any old nlcd_2014_san_antonio.tif? Not needed: the download is reused; only the city outline step changed.
Run from this folder:  python peri_urban_band.py 2014   (or 2015, etc.)
Requires: numpy scipy shapely pyproj rasterio requests matplotlib
Outputs (written next to this script):
  nlcd_2014_san_antonio.tif           downloaded 2014 land cover (30 m, UTM 14N)
  city_polygons.geojson               city polygons used (WGS 84)
  peri_urban_band_results.csv         band width and site position for every run
  peri_urban_band_figure.png          maps of every run
"""
from pathlib import Path
import json
import numpy as np
import requests
import pyproj
import rasterio
from rasterio import features
from rasterio.transform import from_origin
from scipy import ndimage, stats
from scipy.signal import find_peaks, fftconvolve
import shapely
from shapely.geometry import shape, mapping, Point, Polygon, LineString
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parent
CRS = 32614                                  # WGS 84 / UTM zone 14N
PROMINENCE_KM = [0.5, 1.0, 2.0]              # minimum size of a growth projection
SAMPLE_M = 50.0                              # spacing of points along the city boundary
WINDOW_M = 500                               # radius of the neighbourhood used to judge urban density
URBAN_SHARE = 0.5                            # urban = >50% developed within WINDOW_M (MacGregor-Fors 2011)
CORRIDOR_M = 300                             # strips narrower than ~2x this (highways, ribbons) are cut
DEVELOPED = {"classes 22-24": [22, 23, 24],  # low to high intensity (main run)
             "classes 21-24": [21, 22, 23, 24]}  # adds developed open space (sensitivity)
SITES = {"Urban-edge": (29 + 18/60 + 10/3600, -(98 + 31/60 + 6/3600)),
         "Rural":      (29 + 15/60 + 32/3600, -(98 + 42/60 + 29/3600))}
NLCD = "https://di-nlcd.img.arcgis.com/arcgis/rest/services/USA_NLCD_Annual_LandCover/ImageServer"
CENSUS = ROOT / "census_2010_san_antonio.geojson"
import sys
YEAR = int(sys.argv[1]) if len(sys.argv) > 1 else 2014   # e.g. python peri_urban_band.py 2015
RASTER = ROOT / f"nlcd_{YEAR}_san_antonio.tif"

to_utm = pyproj.Transformer.from_crs(4326, CRS, always_xy=True)
to_wgs = pyproj.Transformer.from_crs(CRS, 4326, always_xy=True)
def utm(geom): return shapely.transform(geom, lambda xy: np.column_stack(to_utm.transform(xy[:, 0], xy[:, 1])))
def wgs(geom): return shapely.transform(geom, lambda xy: np.column_stack(to_wgs.transform(xy[:, 0], xy[:, 1])))
def main_body(geom):
    """Largest part of the city, outline only (holes filled)."""
    parts = getattr(geom, "geoms", [geom])
    return Polygon(max(parts, key=lambda p: p.area).exterior)

# ---------------------------------------------------------------- step 1: city polygons
census = utm(shape(json.loads(CENSUS.read_text())["features"][0]["geometry"]))
xmin, ymin, xmax, ymax = (np.array(census.bounds) + [-10000, -10000, 10000, 10000]).round(-3)

def download_nlcd_2014():
    """2014 Annual NLCD land cover for the whole city, in tiles (servers cap image size)."""
    item = requests.get(NLCD + "/query", timeout=120, params={
        "f": "json", "where": f"Year = {YEAR}", "outFields": "OBJECTID,Name,Year",
        "returnGeometry": "false"}).json()["features"]
    item = [f["attributes"] for f in item if "LndCov" in f["attributes"]["Name"]][0]
    print("NLCD raster:", item)
    res, tile = 30, 1500                     # 1500 px = 45 km per tile
    nx, ny = int((xmax - xmin) / res), int((ymax - ymin) / res)
    out = np.zeros((ny, nx), np.uint8)
    for r0 in range(0, ny, tile):
        for c0 in range(0, nx, tile):
            w, h = min(tile, nx - c0), min(tile, ny - r0)
            bx = (xmin + c0*res, ymax - (r0+h)*res, xmin + (c0+w)*res, ymax - r0*res)
            rq = requests.get(NLCD + "/exportImage", timeout=300, params={
                "f": "image", "bbox": ",".join(map(str, bx)), "bboxSR": CRS, "imageSR": CRS,
                "size": f"{w},{h}", "format": "tiff", "pixelType": "U8",
                "interpolation": "RSP_NearestNeighbor",
                "mosaicRule": json.dumps({"mosaicMethod": "esriMosaicLockRaster",
                                          "lockRasterIds": [item["OBJECTID"]]}),
                "renderingRule": json.dumps({"rasterFunction": "None"})})
            rq.raise_for_status()
            with rasterio.MemoryFile(rq.content) as mf, mf.open() as src:
                out[r0:r0+h, c0:c0+w] = src.read(1)[:h, :w]
            print(f"  tile row {r0} col {c0} done")
    with rasterio.open(RASTER, "w", driver="GTiff", width=nx, height=ny, count=1, dtype="uint8",
                       crs=f"EPSG:{CRS}", transform=from_origin(xmin, ymax, res, res)) as dst:
        dst.write(out, 1)

if not RASTER.exists():
    download_nlcd_2014()
with rasterio.open(RASTER) as src:
    lc, transform, px = src.read(1), src.transform, src.res[0]

def city_from_nlcd(classes):
    """Urban = more than URBAN_SHARE of land developed within WINDOW_M (MacGregor-Fors 2011:
    >50% built cover at city scale). Thin corridors are cut, the main body is kept, holes filled."""
    dev = np.isin(lc, classes).astype(np.float32)
    k = int(round(WINDOW_M / px))
    disk = (np.hypot(*np.mgrid[-k:k+1, -k:k+1]) <= k).astype(np.float32)
    share = fftconvolve(dev, disk / disk.sum(), mode="same")
    urban = share > URBAN_SHARE
    j = int(round(CORRIDOR_M / px))
    urban = ndimage.binary_opening(urban, structure=np.hypot(*np.mgrid[-j:j+1, -j:j+1]) <= j)
    lab, n = ndimage.label(urban)
    body = ndimage.binary_fill_holes(lab == (np.bincount(lab.ravel())[1:].argmax() + 1))
    edge = body[0].any() or body[-1].any() or body[:, 0].any() or body[:, -1].any()
    if edge:
        print(f"WARNING: urban body for {classes} touches the raster edge; enlarge the download box")
    polys = [shape(g) for g, v in features.shapes(body.astype(np.uint8), mask=body, transform=transform) if v == 1]
    return main_body(shapely.union_all(polys))

cities = {f"NLCD {YEAR} {k}": city_from_nlcd(v) for k, v in DEVELOPED.items()}
cities["Census 2010 urbanized area"] = main_body(census)
sites = {k: Point(*to_utm.transform(lon, lat)) for k, (lat, lon) in SITES.items()}

# ---------------------------------------------------------------- steps 2-4
def band(city, prominence_km):
    c = np.array(city.centroid.coords[0])
    ring = city.exterior
    P = np.array([ring.interpolate(s).coords[0] for s in np.arange(0, ring.length, SAMPLE_M)])
    r = np.hypot(*(P - c).T); n = len(r)
    pk, _ = find_peaks(np.r_[r, r, r], prominence=prominence_km * 1000)
    pk = np.unique(pk[(pk >= n) & (pk < 2*n)] - n)            # step 2: projection apexes
    smooth = shapely.make_valid(Polygon(P[pk]))
    smooth = max(getattr(smooth, "geoms", [smooth]), key=lambda g: g.area)
    depth = []                                                # step 3: notch depths
    for i in range(len(pk)):
        a, b = pk[i], pk[(i + 1) % len(pk)]
        idx = np.arange(a, b + 1) if b > a else np.r_[np.arange(a, n), np.arange(0, b + 1)]
        chord = LineString([P[a], P[b]])
        depth.append(max(chord.distance(Point(*P[j])) for j in idx))
    depth = np.array(depth)
    se = depth.std(ddof=1) / np.sqrt(len(depth))
    width = depth.mean() + stats.t.ppf(0.975, len(depth) - 1) * se   # step 4a
    inner = smooth.buffer(-width, join_style="mitre")                # step 4b
    return dict(apex=P[pk], smooth=smooth, inner=inner, n=len(pk),
                mean_km=depth.mean()/1000, ci_km=(width - depth.mean())/1000, width_km=width/1000)

def classify(pt, b):
    if not b["smooth"].contains(pt):
        return "extra-urban", -b["smooth"].exterior.distance(pt)/1000
    d = b["smooth"].exterior.distance(pt)/1000
    return ("peri-urban" if d <= b["width_km"] else "intra-urban"), d

rows, runs = [], []
for cname, city in cities.items():
    for prom in PROMINENCE_KM:
        b = band(city, prom); runs.append((cname, prom, city, b))
        row = {"city_polygon": cname, "city_area_km2": round(city.area/1e6, 1),
               "min_projection_km": prom, "n_projections": b["n"],
               "mean_notch_depth_km": round(float(b["mean_km"]), 2), "ci95_km": round(float(b["ci_km"]), 2),
               "band_width_km": round(float(b["width_km"]), 2)}
        for s, pt in sites.items():
            zone, d = classify(pt, b)
            row[f"{s}_zone"] = zone
            row[f"{s}_km_inside_smoothed_edge"] = round(d, 2)   # negative = outside
            row[f"{s}_km_to_city_polygon"] = round(city.exterior.distance(pt)/1000 * (1 if not city.contains(pt) else -1), 2)
        rows.append(row)
        print(row)

import csv
with open(ROOT / f"peri_urban_band_results_{YEAR}.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
(ROOT / f"city_polygons_{YEAR}.geojson").write_text(json.dumps({"type": "FeatureCollection", "features": [
    {"type": "Feature", "properties": {"name": k, "area_km2": round(v.area/1e6, 1)}, "geometry": mapping(wgs(v))}
    for k, v in cities.items()]}))

# ---------------------------------------------------------------- figure
fig, axes = plt.subplots(len(cities), len(PROMINENCE_KM), figsize=(6*len(PROMINENCE_KM), 6*len(cities)))
for ax, (cname, prom, city, b) in zip(np.atleast_2d(axes).ravel(), runs):
    ax.fill(*city.exterior.xy, color="#c8c8c8", lw=0, label="city polygon")
    ax.plot(*b["smooth"].exterior.xy, color="#0072B2", lw=1.2, label="smoothened city polygon")
    for g in getattr(b["inner"], "geoms", [b["inner"]]):
        if not g.is_empty: ax.plot(*g.exterior.xy, "--", color="#0072B2", lw=1, label="inner edge of peri-urban band")
    ax.plot(*b["apex"].T, ".", color="#D55E00", ms=5, label="growth-projection apex")
    for s, pt in sites.items():
        ax.plot(pt.x, pt.y, "k*", ms=13); ax.annotate(f"{s}: {classify(pt, b)[0]}", (pt.x, pt.y),
                                                      xytext=(6, 6), textcoords="offset points", fontsize=9)
    ax.set_title(f"{cname}\nprojections >= {prom} km: n = {b['n']}, band = {b['width_km']:.2f} km", fontsize=10)
    ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
h, l = ax.get_legend_handles_labels(); u = dict(zip(l, h))
fig.legend(u.values(), u.keys(), loc="lower center", ncol=4, frameon=False)
plt.tight_layout(rect=(0, 0.03, 1, 1))
plt.savefig(ROOT / f"peri_urban_band_figure_{YEAR}.png", dpi=150)
print("wrote peri_urban_band_results.csv, city_polygons.geojson, peri_urban_band_figure.png")