class_name LightKeys
extends RefCounted
## 하루의 빛. 웹 판 world3d.js 의 KEYS(일곱 마디)를 표 하나로 옮기고 그림 방향에 맞춤.
## - 해는 낮게 듦. 한낮에도 높이 0.46(약 26도)를 넘지 않아 그림자가 김
## - 그늘은 보랏빛: 바닥 빛(ambient)을 빛깔표의 그늘 빛(7D72A0) 쪽으로
## - 해 질 녘은 웹 판(햇빛 1, 0.5, 0.28)보다 덜 붉게. 빛깔은 따뜻하되 물건이 붉게 뜨지 않게
## - 밤은 어둡지만 읽히게. 달빛은 푸른 보랏빛
## t 는 하루 가운데의 자리(0 새벽 시작, 1 밤 끝). 웹 판 phases: 새벽 0.12까지, 낮 0.62까지, 해 질 녘 0.80까지, 밤.
## 해의 방향(el 높이, az 방위)은 웹 판과 같은 셈(그 방향에 해가 있음).



static func _ss(a: float, b: float, x: float) -> float:
	return WorldNoise.sstep(a, b, x)


## t 자리의 값을 섞어 돌려줌: sun_dir(해 쪽), sun_color, sun_energy, amb, amb_energy, top, hor, fog, glow, cl, cs, stars, ex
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
