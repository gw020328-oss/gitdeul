"""13_aoa_species.py 의 종별 기준(cache/aoaSp.json)을 학생 JSON 에 넣는다. 판 전체 하나의 기준(aoa, aoa5)은 뺀다.
H: 문턱 배수. r <= 1 범위 안, 1 < r <= H 덜 확실, r > H 아직 모름 (results/aoa_species.json 의 근거로 3 을 고름)"""
import json
from pathlib import Path
E = Path(__file__).resolve().parents[1]; M = json.load(open(E / "export/student_field.json")); A = json.load(open(E / "cache/aoaSp.json"))
A["hard"] = 3.0; M["aoaSp"] = A; M.pop("aoa", None); M.pop("aoa5", None)
M["hintRule"] = "literature"   # 귀띔은 문헌 방향이 있는 땅만 권함 (12월 8일, README 16장)
json.dump(M, open(E / "export/student_field.json", "w"), ensure_ascii=False, separators=(",", ":")); print("ok")
