class_name StreamLight
extends RefCounted
## 봄 냇가의 하루의 빛과 먼 산. 꼴은 들녘의 LightKeys.KEYS 와 같고(해의 방향과 세기는 들녘과 같음),
## 하늘, 안개, 그늘, 구름 빛만 그림 방향의 봄 냇가 빛깔표로 바꿈.
## - 하늘 위 A7CBE3, 아래 EEF0DC. 안개 낮 E6ECD9, 해 질 녘 EBC9A6
## - 그늘은 푸르고 보랏빛(빛깔표 6F82A8. 웹 판 냇가의 반구 빛 B8BFF0 쪽)
## - 새벽과 밤은 들녘과 거의 같게 두고 조금 푸르게

const KEYS := [
	{"t": 0.00, "el": 0.13, "az": -2.5, "sun": "ffd0ae", "si": 1.52, "amb": "8088b4", "ae": 0.55, "top": "92a8cc", "hor": "efd2bc", "fog": "dccfc4", "glow": 0.7, "cl": "ffe6d4", "cs": "9fa2bc", "stars": 0.15, "ex": 1.0},
	{"t": 0.15, "el": 0.30, "az": -2.9, "sun": "ffe6c8", "si": 1.92, "amb": "8790ba", "ae": 0.62, "top": "a7cbe3", "hor": "eef0dc", "fog": "e6ecd9", "glow": 0.5, "cl": "fffaf0", "cs": "bcc6d4", "stars": 0.0, "ex": 1.0},
	{"t": 0.40, "el": 0.46, "az": -3.5, "sun": "fff1d6", "si": 2.08, "amb": "8a93bc", "ae": 0.64, "top": "a7cbe3", "hor": "eef0dc", "fog": "e6ecd9", "glow": 0.4, "cl": "fffcf4", "cs": "c2cad8", "stars": 0.0, "ex": 1.0},
	{"t": 0.62, "el": 0.28, "az": -4.2, "sun": "ffe2bc", "si": 1.95, "amb": "8a8fb8", "ae": 0.62, "top": "a3c4df", "hor": "efe6cc", "fog": "e8e3cc", "glow": 0.55, "cl": "fff3e2", "cs": "c0c2d0", "stars": 0.0, "ex": 1.0},
	{"t": 0.74, "el": 0.12, "az": -4.6, "sun": "ffc48e", "si": 2.08, "amb": "8c84b0", "ae": 0.62, "top": "9eaed2", "hor": "f0cfa8", "fog": "ebc9a6", "glow": 0.85, "cl": "ffdcbc", "cs": "a596b4", "stars": 0.0, "ex": 1.0},
	{"t": 0.82, "el": 0.42, "az": -1.2, "sun": "a8bce8", "si": 0.67, "amb": "565e8e", "ae": 0.55, "top": "263460", "hor": "48527c", "fog": "3c466c", "glow": 0.25, "cl": "5c6892", "cs": "3a4268", "stars": 0.8, "ex": 1.15},
	{"t": 1.00, "el": 0.55, "az": -1.8, "sun": "a0b6e6", "si": 0.61, "amb": "4c5586", "ae": 0.5, "top": "1d2a54", "hor": "3a446e", "fog": "333e62", "glow": 0.2, "cl": "4c5684", "cs": "313a60", "stars": 1.0, "ex": 1.15},
]

## 먼 산 겹들(far_land.gd 의 RIDGES 꼴): 안쪽, 바깥 반지름, 가장 높은 곳, 씨앗, 아래 빛, 위 빛, 꼭대기 눈.
## 가까운 겹은 연두, 먼 겹일수록 푸르고 옅음(빛깔표 9DB89C, 86A39A, B5C7C0). 봄이라 눈 없음
const RIDGES := [
	[12.5, 20.0, 2.0, 3, "8fae86", "a9c49a", 0.0],
	[21.0, 31.0, 6.0, 1, "7f9c92", "9db89c", 0.0],
	[34.0, 50.0, 13.0, 2, "86a39a", "b0c4bc", 0.0],
	[54.0, 76.0, 22.0, 5, "a9bdb8", "cfdcd6", 0.0],
]

## 들 너머 너른 들의 빛깔
const PLAIN := Color("adc07c")


## t 자리의 값(LightKeys.at 과 같은 셈을 이 표로)
static func at(t: float) -> Dictionary:
	var i := 0
	while i < KEYS.size() - 2 and t > KEYS[i + 1]["t"]:
		i += 1
	var a: Dictionary = KEYS[i]
	var b: Dictionary = KEYS[i + 1]
	var f := WorldNoise.sstep(a["t"], b["t"], t)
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
