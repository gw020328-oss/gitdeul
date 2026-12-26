"""GD-60 모델용 표: 게임의 숲 이웃마다 자료에 몇 건이 어떤 꼴로 있는가.
나오는 것: results/data_table.json, results/data_table.md"""
import json, numpy as np, pandas as pd
from pathlib import Path
HERE = Path(__file__).resolve().parent; C = HERE.parent / "cache"; RES = HERE.parent / "results"; ROOT = HERE.parents[2]
GAME = [("goral", "산양", "Naemorhedus caudatus", "mammal"), ("flyingsquirrel", "하늘다람쥐", "Pteromys volans", "mammal"),
        ("scopsowl", "소쩍새", "Otus sunia", "bird"), ("hawkowl", "솔부엉이", "Ninox japonica", "bird"), ("badger", "오소리", "Meles leucurus", "mammal"),
        ("roedeer", "노루", "Capreolus pygargus", "mammal"), ("chipmunk", "다람쥐", "Tamias sibiricus", "mammal"), ("redsquirrel", "청설모", "Sciurus vulgaris", "mammal"),
        ("hare", "멧토끼", "Lepus coreanus", "mammal"), ("sika", "꽃사슴", "Cervus nippon", "mammal")]
R = pd.read_parquet(C / "records.parquet"); ev = pd.read_parquet(C / "events.parquet"); Yz = np.load(C / "Y.npz"); Y = Yz["Y"]; sp = pd.read_csv(C / "species.csv")
b34 = pd.read_parquet(C / "rec_nes34_bird.parquet"); n3 = b34[b34.src == "nes3"]
gb = pd.read_csv(ROOT / "data_raw/gbif_mammals/kr_mammals_2015_2026.csv.gz")
def ndec(v):
    r = repr(round(float(v), 7)); return len(r.split(".")[-1]) if "." in r else 0
out = []
for gid, ko, sci, grp in GAME:
    r = R[R.sp == ko]; row = {"id": gid, "국명": ko, "학명": sci}
    for s in ["nes5", "nes4", "knps"]: row[f"기록_{s}"] = int((r.src == s).sum())
    row["기록_nes3"] = int((n3.sp_ko.astype(str).str.replace(" ", "") == ko).sum())
    g = gb[gb.species == sci]; row["기록_gbif"] = int(len(g))
    if len(r):
        dd = r.lat.sample(min(3000, len(r)), random_state=0).map(ndec)
        row["좌표_10m보다_정밀"] = round(float((dd >= 4).mean()), 3)
        row["달"] = r.month.value_counts().sort_index().to_dict(); row["4_8월_비율"] = round(float(r.month.between(4, 8).mean()), 3)
        row["해"] = f"{int(r.year.min())}~{int(r.year.max())}"
    m = sp[sp.sp == ko]
    if len(m):
        j = m.index[0]; mask = Yz["M"][:, j]; y = Y[mask, j]
        row["모델_사건_있음"] = int(y.sum()); row["모델_사건_없음"] = int(mask.sum() - y.sum())
        row["있음_칸"] = int(ev[mask][y == 1][["cx", "cy"]].drop_duplicates().shape[0])
        row["있음_출처"] = ev[mask][y == 1].src.value_counts().to_dict()
        e = ev[mask][y == 1]; row["국립공원_안_비율"] = round(float((e.src == "knps").mean()), 3)
    else:
        row["모델_사건_있음"] = 0
    out.append(row)
# 사건의 꼴
evs = ev.groupby(["src", "grp"]).agg(사건=("ei", "size"), 칸=("cx", "size"), 종수_가운데=("nsp", "median"), 기록수_가운데=("nrec", "median"), 해_처음=("year", "min"), 해_끝=("year", "max")).reset_index()
bins = pd.cut(sp.events, [0, 49, 199, 10 ** 9], labels=["50 미만", "50~200", "200 이상"])
res = {"species": out, "events": evs.to_dict("records"), "모델_종_수": sp.grp.value_counts().to_dict(), "구간별_종_수": pd.crosstab(sp.grp, bins).to_dict()}
json.dump(res, open(RES / "data_table.json", "w"), ensure_ascii=False, indent=1, default=str)
print(json.dumps(res, ensure_ascii=False, indent=1, default=str))
