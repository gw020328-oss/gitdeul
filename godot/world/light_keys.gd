class_name LightKeys
extends RefCounted
## 하루의 빛. 웹 판 world3d.js 의 KEYS(일곱 마디)를 표 하나로 옮기고 그림 방향에 맞춤.
## - 해는 낮게 듦. 한낮에도 높이 0.46(약 26도)를 넘지 않아 그림자가 김
## - 그늘은 보랏빛: 바닥 빛(ambient)을 빛깔표의 그늘 빛(7D72A0) 쪽으로
## - 해 질 녘은 웹 판(햇빛 1, 0.5, 0.28)보다 덜 붉게. 빛깔은 따뜻하되 물건이 붉게 뜨지 않게
## - 밤은 어둡지만 읽히게. 달빛은 푸른 보랏빛
## t 는 하루 가운데의 자리(0 새벽 시작, 1 밤 끝). 웹 판 phases: 새벽 0.12까지, 낮 0.62까지, 해 질 녘 0.80까지, 밤.
## 해의 방향(el 높이, az 방위)은 웹 판과 같은 셈(그 방향에 해가 있음).

const KEYS := [
	{"t": 0.00, "el": 0.13, "az": -2.5, "sun": "ffc9a6", "si": 1.52, "amb": "8a7fb2", "ae": 0.55, "top": "8f9dc8", "hor": "efc9b8", "fog": "dcc6c2", "glow": 0.7, "cl": "ffe2d0", "cs": "a49ab8", "stars": 0.15, "ex": 1.0},
	{"t": 0.15, "el": 0.30, "az": -2.9, "sun": "ffe0c0", "si": 1.92, "amb": "8e86b4", "ae": 0.62, "top": "a9bdd8", "hor": "f1d8c0", "fog": "e5d5c6", "glow": 0.5, "cl": "fff6ec", "cs": "c2bccf", "stars": 0.0, "ex": 1.0},
	{"t": 0.40, "el": 0.46, "az": -3.5, "sun": "ffe9d2", "si": 2.08, "amb": "9088b4", "ae": 0.64, "top": "a9bdd8", "hor": "f1d8c0", "fog": "e5d5c6", "glow": 0.4, "cl": "fff8f0", "cs": "c6c1d2", "stars": 0.0, "ex": 1.0},
	{"t": 0.62, "el": 0.28, "az": -4.2, "sun": "ffdcb8", "si": 1.95, "amb": "8d84b2", "ae": 0.62, "top": "a6b8d6", "hor": "f2d4b8", "fog": "e6d2c0", "glow": 0.55, "cl": "fff0e0", "cs": "c4b9cc", "stars": 0.0, "ex": 1.0},
	{"t": 0.74, "el": 0.12, "az": -4.6, "sun": "ffc59c", "si": 2.08, "amb": "917fae", "ae": 0.62, "top": "9da2cc", "hor": "f0c2a2", "fog": "e2b39b", "glow": 0.85, "cl": "ffd8b8", "cs": "a58fb2", "stars": 0.0, "ex": 1.0},
	{"t": 0.82, "el": 0.42, "az": -1.2, "sun": "a8b8ea", "si": 0.67, "amb": "5a5c8c", "ae": 0.55, "top": "28305a", "hor": "4b4d78", "fog": "3e4268", "glow": 0.25, "cl": "5f6390", "cs": "3c3f66", "stars": 0.8, "ex": 1.15},
	{"t": 1.00, "el": 0.55, "az": -1.8, "sun": "a0b2e6", "si": 0.61, "amb": "4f5284", "ae": 0.5, "top": "1f2650", "hor": "3d406a", "fog": "353a60", "glow": 0.2, "cl": "4f5482", "cs": "33375e", "stars": 1.0, "ex": 1.15},
]


static func _ss(a: float, b: float, x: float) -> float:
	return WorldNoise.sstep(a, b, x)


## t 자리의 값을 섞어 돌려줌: sun_dir(해 쪽), sun_color, sun_energy, amb, amb_energy, top, hor, fog, glow, cl, cs, stars, ex
static func at(t: float) -> Dictionary:
	var i := 0
	while i < KEYS.size() - 2 and t > KEYS[i + 1]["t"]:
		i += 1
	var a: Dictionary = KEYS[i]
	var b: Dictionary = KEYS[i + 1]
	var f := _ss(a["t"], b["t"], t)
	# 해 질 녘에서 밤으로 넘어갈 때는 해가 지고 달이 뜸: 방향을 섞지 않고 바꿈 (웹 판과 같음)
	var jump := absf(a["az"] - b["az"]) > 2.0
	var el: float
	var az: float
	if jump:
		el = a["el"] * (1.0 - f * 2.0) if f < 0.5 else b["el"] * (f * 2.0 - 1.0)
		az = a["az"] if f < 0.5 else b["az"]
	else:
		el = lerpf(a["el"], b["el"], f)
		az = lerpf(a["az"], b["az"], f)
	var out := {}
	out["sun_dir"] = Vector3(cos(az) * cos(el), sin(el) + 0.02, sin(az) * cos(el)).normalized()
	out["el"] = el
	var si := lerpf(a["si"], b["si"], f)
	if jump:
		si *= absf(f * 2.0 - 1.0) * 0.8 + 0.2
	out["sun_energy"] = si
	for k in ["sun", "amb", "top", "hor", "fog", "cl", "cs"]:
		out[k] = Color(a[k]).lerp(Color(b[k]), f)
	for k in ["ae", "glow", "stars", "ex"]:
		out[k] = lerpf(a[k], b[k], f)
	return out
