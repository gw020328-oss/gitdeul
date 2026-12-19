class_name LightKeys
extends RefCounted
## 하루의 빛. 웹 판 world3d.js 의 KEYS(일곱 마디)를 표 하나로 옮기고 그림 방향에 맞춤.
## - 해는 낮게 듦. 한낮에도 높이 0.46(약 26도)를 넘지 않아 그림자가 김
## - 그늘은 보랏빛: 바닥 빛(ambient)을 빛깔표의 그늘 빛(7D72A0) 쪽으로
## - 해 질 녘은 웹 판(햇빛 1, 0.5, 0.28)보다 덜 붉게. 빛깔은 따뜻하되 물건이 붉게 뜨지 않게
## - 밤은 어둡지만 읽히게. 달빛은 푸른 보랏빛
## t 는 하루 가운데의 자리(0 새벽 시작, 1 밤 끝). 웹 판 phases: 새벽 0.12까지, 낮 0.62까지, 해 질 녘 0.80까지, 밤.
## 해의 방향(el 높이, az 방위)은 웹 판과 같은 셈(그 방향에 해가 있음).



## 낮의 해를 더 올리는 몫(라디안). 0 이면 표 그대로(한낮 0.46, 약 26도)
const SUN_LIFT := 0.0


static func _ss(a: float, b: float, x: float) -> float:
	return WorldNoise.sstep(a, b, x)


## t 자리의 값을 섞어 돌려줌: sun_dir(해 쪽), sun_color, sun_energy, amb, amb_energy, top, hor, fog, glow, cl, cs, stars, ex, warm, night(_accent 의 세기)
static func at(t: float, keys: Array = []) -> Dictionary:
	var ks: Array = keys if not keys.is_empty() else (load("res://world/zones/field/zone.gd") as GDScript).new().light_keys()
	var i := 0
	while i < ks.size() - 2 and t > ks[i + 1]["t"]:
		i += 1
	var a: Dictionary = ks[i]
	var b: Dictionary = ks[i + 1]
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
	# 낮의 해를 올리는 몫(SUN_LIFT). 새벽과 해 질 녘(el 0.13 아래)은 그대로, 한낮(0.46)에 다 더함. 밤(달)은 건드리지 않음
	if not jump and float(a["stars"]) + float(b["stars"]) < 0.5:
		el += SUN_LIFT * _ss(0.13, 0.46, el)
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
	# 마디가 따뜻하게 미는 세기를 줄일 수 있음(acc_warm, 없으면 1). 해 질 녘 끝의 푸른 보라 마디가 다시 주황으로 밀리지 않게
	out["acc_warm"] = lerpf(float(a.get("acc_warm", 1.0)), float(b.get("acc_warm", 1.0)), f)
	_accent(out, t)
	return out


## 때마다의 빛깔을 조금 더 갈라지게 함(그래픽 올리기 11). 구역의 표는 그대로 두고, 섞은 값을 아침과 해 질 녘에는 따뜻하게, 밤에는 푸르게 밂.
## 표마다 따로 고치지 않아 네 구역이 같은 결로 바뀜. 세기는 ACCENT(0이면 예전 그대로)
## warm: 아침(0~0.2, 해 질 녘보다 옅게)과 해 질 녘(0.62~0.82). night: 별의 세기
const ACCENT := 1.0
const WARM := {"sun": [Color(1.0, 0.66, 0.44), 0.3], "hor": [Color(1.0, 0.72, 0.52), 0.35], "fog": [Color(0.98, 0.72, 0.56), 0.25],
	"cl": [Color(1.0, 0.78, 0.6), 0.3], "cs": [Color(0.56, 0.45, 0.66), 0.25], "top": [Color(0.55, 0.56, 0.84), 0.15], "amb": [Color(0.7, 0.52, 0.62), 0.2]}
const NIGHT := {"sun": [Color(0.6, 0.74, 1.0), 0.35], "amb": [Color(0.3, 0.4, 0.74), 0.35], "fog": [Color(0.16, 0.24, 0.5), 0.4],
	"hor": [Color(0.22, 0.3, 0.57), 0.3], "top": [Color(0.1, 0.15, 0.4), 0.2], "cl": [Color(0.32, 0.42, 0.7), 0.25], "cs": [Color(0.2, 0.26, 0.48), 0.25]}


static func _accent(out: Dictionary, t: float) -> void:
	var warm := maxf((1.0 - _ss(0.02, 0.2, t)) * 0.75, _ss(0.6, 0.72, t) * (1.0 - _ss(0.79, 0.83, t))) * ACCENT * float(out.get("acc_warm", 1.0))
	var night := clampf(float(out["stars"]), 0.0, 1.0) * ACCENT
	for k in WARM:
		out[k] = (out[k] as Color).lerp(WARM[k][0], WARM[k][1] * warm)
	for k in NIGHT:
		out[k] = (out[k] as Color).lerp(NIGHT[k][0], NIGHT[k][1] * night)
	out["glow"] = float(out["glow"]) + 0.15 * warm
	out["warm"] = warm
	out["night"] = night
