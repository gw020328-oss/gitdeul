"""하늘다람쥐(GBIF 221점)를 1km 칸으로. 조사 칸에 없는 칸만 땅을 새로 셈.
나오는 것: cache/fsq_cells.parquet (하늘다람쥐가 있는 칸), cache/fsq_extra_cells.parquet (땅을 셀 칸)"""
import sys, numpy as np, pandas as pd
from pathlib import Path
HERE = Path(__file__).resolve().parent; ROOT = HERE.parents[2]; C = HERE.parent / "cache"; sys.path.insert(0, str(ROOT / "model/scripts"))
from geo import to_tm
g = pd.read_csv(ROOT / "data_raw/gbif_mammals/kr_mammals_2015_2026.csv.gz")
g = g[(g.species == "Pteromys volans") & g.decimalLatitude.between(33, 39)]; n0 = len(g)
g = g[~(g.coordinateUncertaintyInMeters > 2000)]   # 불확실 반경 2km 넘는 점은 뺌
x, y = to_tm(g.decimalLatitude.values, g.decimalLongitude.values, 5179)
f = pd.DataFrame({"cx": np.floor(x / 1000).astype(int), "cy": np.floor(y / 1000).astype(int), "year": g.year.values})
fc = f.groupby(["cx", "cy"]).size().rename("n").reset_index(); fc.to_parquet(C / "fsq_cells.parquet", index=False)
cells = pd.read_parquet(C / "cells.parquet"); ex = fc.merge(cells, how="left", indicator=True); ex = ex[ex._merge == "left_only"][["cx", "cy"]]
ex.to_parquet(C / "fsq_extra_cells.parquet", index=False)
print("점", n0, "반경 2km 안", len(g), "칸", len(fc), "조사 칸 밖", len(ex), "해", g.year.value_counts().sort_index().to_dict(), "불확실 반경", g.coordinateUncertaintyInMeters.describe().round(0).to_dict())
