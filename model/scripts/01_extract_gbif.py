"""GBIF eBird zip에서 필요한 열만 읽어 둔다. zip은 풀지 않는다.
나오는 것: cache/obs_all.parquet (모든 달, 좌표 있는 기록, 필요한 열만)"""
import sys, time, zipfile, pandas as pd
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
ZIP = ROOT / "data_raw/ebird/gbif_download/0010786-261118162104854.zip"
OUT = ROOT / "model/cache/obs_all.parquet"
COLS = ["eventID", "species", "decimalLatitude", "decimalLongitude", "year", "month", "day",
        "individualCount", "samplingProtocol", "samplingEffort", "coordinateUncertaintyInMeters", "locality", "taxonRank", "recordedBy"]
t0 = time.time(); parts = []
with zipfile.ZipFile(ZIP) as z, z.open("occurrence.txt") as fh:
    for i, ch in enumerate(pd.read_csv(fh, sep="\t", usecols=COLS, dtype=str, quoting=3, chunksize=200_000, on_bad_lines="warn")):
        parts.append(ch); print("chunk", i, len(ch), round(time.time() - t0), "s", flush=True)
df = pd.concat(parts, ignore_index=True)
for c in ["decimalLatitude", "decimalLongitude", "coordinateUncertaintyInMeters"]: df[c] = pd.to_numeric(df[c], errors="coerce")
for c in ["year", "month", "day"]: df[c] = pd.to_numeric(df[c], errors="coerce").astype("Int16")
df.to_parquet(OUT, index=False)
print("rows", len(df), "events", df.eventID.nunique(), "species", df.species.nunique(), round(time.time() - t0), "s")
print(df.samplingProtocol.value_counts().head(10)); print(df.samplingEffort.dropna().head(10).tolist()); print(df.taxonRank.value_counts())
