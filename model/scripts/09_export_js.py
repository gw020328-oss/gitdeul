"""export/student_field.json 을 브라우저에서 바로 읽는 JS 로 감싼다 (서버 없이 <script> 하나로 읽게).
나오는 것: export/student_field.js (전역 GD_FIELD_MODEL)"""
from pathlib import Path
E = Path(__file__).resolve().parents[1] / "export"
src = (E / "student_field.json").read_text(encoding="utf-8")
(E / "student_field.js").write_text("/* 깃들 겨울 들녘 학생 모델. model/scripts/06_student.py 가 만든 것을 09_export_js.py 로 감쌌다. 손으로 고치지 않는다.\n"
                                    "   탐조 기록: GBIF.org (23 November 2026) GBIF Occurrence Download https://doi.org/10.15468/dl.mkjcs3 */\n"
                                    "window.GD_FIELD_MODEL = " + src + ";\n", encoding="utf-8")
print("student_field.js", round((E / "student_field.js").stat().st_size / 1024), "KB")
