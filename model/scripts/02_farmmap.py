"""팜맵 시도 zip 10개를 풀지 않고 읽어, 필지마다 중심(EPSG:5179), 넓이, 구분을 남긴다.
나오는 것: cache/farm_parcels.parquet (x, y, area, cls). cls: 논, 밭, 과수, 시설, 비경지"""
import glob, time, zipfile, numpy as np, pandas as pd
from pathlib import Path
from geo import read_dbf, iter_polygons, poly_area_centroid
ROOT = Path(__file__).resolve().parents[2]; t0 = time.time(); out = []
for zp in sorted(glob.glob(str(ROOT / "data_raw/farmmap/*.zip"))):
    z = zipfile.ZipFile(zp); shps = [n for n in z.namelist() if n.lower().endswith(".shp")]
    for n in shps:
        b = n[:-4]; cpg = [m for m in z.namelist() if m.lower() == (b + ".cpg").lower()]
        enc = z.read(cpg[0]).decode().strip().lower() if cpg else "cp949"; enc = "cp949" if enc in ("euc-kr", "euckr", "cp949", "949") else enc
        D, _ = read_dbf(z.read(b + ".dbf"), fields=["CLSF_NM"], encoding=enc)
        c = np.array([poly_area_centroid(r) for i, r in iter_polygons(z.read(n))])
        if len(c) != len(D["CLSF_NM"]): print("  길이가 다름", n, len(c), len(D["CLSF_NM"]))
        m = min(len(c), len(D["CLSF_NM"]))
        out.append(pd.DataFrame({"x": c[:m, 1], "y": c[:m, 2], "area": c[:m, 0].astype("float32"), "cls": pd.Categorical(D["CLSF_NM"][:m])}))
    print(Path(zp).name, len(shps), "묶음", sum(len(o) for o in out), "필지", round(time.time() - t0), "s", flush=True)
df = pd.concat(out, ignore_index=True); df["cls"] = df.cls.astype("category")
df.to_parquet(ROOT / "model/cache/farm_parcels.parquet", index=False)
print(df.groupby("cls", observed=True).area.agg(["count", "sum"]).assign(km2=lambda t: t["sum"] / 1e6)); print("done", round(time.time() - t0), "s")
