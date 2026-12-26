class_name IntruderLand
extends RefCounted
## 불청객이 땅을 보고 옴(GD-46). 구역마다 "치우침" 0~1을 세어 불청객이 올 문턱에 배를 곱하고, 까닭과 줄일 땅을 말해 줌.
## 스위치는 config.json 의 intruderLand. Game 이 켜졌을 때만 Sim.intruder_land 에 꽂음. 안 꽂은 Sim(웹 판과의 금본, 균형 모의)은 전과 똑같음.
## 값과 글은 data/intruder_land.json. 냇가의 값은 학생 모델이 낸 칸마다의 변화와 깊은 물의 문헌 값.
## 모델의 점수는 바로 쓰지 않음(까닭은 data/intruder_land.json 의 from).
## 저장에는 아무것도 더하지 않음.
##
##   var il := IntruderLand.new(content)
##   il.lean("stream", n)          {"bass": 0.7, "bluegill": 0.5}   (n 은 rules.counts)
##   il.factor("stream", n)        0.3 ~ 1.6
##   il.blame("stream", n)         탓인 땅의 id 둘까지. 없으면 []

const PATH := "res://data/intruder_land.json"

var content: Content
var D: Dictionary
## 들어온 아침의 땅으로 정한 까닭: 구역 -> [불청객, 들어온 날, 땅 목록]. 저장하지 않고, 없으면 지금 땅으로 셈함
var _why := {}


func _init(c: Content, data: Variant = null) -> void:
	content = c
	D = data if data is Dictionary else Cfg.read_json(PATH)


static func is_on() -> bool:
	return Num.truthy(Cfg.d().get("intruderLand"))


func has(zone_id: String) -> bool:
	return D.zones.has(zone_id)


## 칸의 몫으로 세는 규칙: 땅마다 lo 에서 hi 까지 오르는 몫에 w 를 곱해 더함
static func _by_tiles(tiles: Dictionary, n: Dictionary) -> float:
	var cells := maxf(1.0, Rules.g(n, "cells"))
	var s := 0.0
	for t in tiles:
		var o: Dictionary = tiles[t]
		s += float(o.w) * Rules.cl((Rules.g(n, t) / cells - float(o.lo)) / (float(o.hi) - float(o.lo)))
	return s


## 그 불청객이 좋아하는 땅의 몫(0과 1에서 자르지 않음)
func liked(zone_id: String, id: String, n: Dictionary) -> float:
	return _by_tiles(D.zones[zone_id].tiles[id], n)


## 그 구역의 불청객이 좋아하는 땅(w 가 0보다 큰 것)
static func liked_tiles(z: Dictionary) -> Array:
	var t: Dictionary = z.tiles[z.ids[0]]
	return t.keys().filter(func(k): return float(t[k].w) > 0.0)


## 불청객마다의 치우침 0~1: 좋아하는 땅의 몫만 봄
func lean(zone_id: String, n: Dictionary) -> Dictionary:
	var out := {}
	for id in D.zones[zone_id].ids:
		out[id] = Rules.cl(liked(zone_id, id, n))
	return out


func skew(zone_id: String, n: Dictionary) -> float:
	var m := 0.0
	var l := lean(zone_id, n)
	for id in l:
		m = maxf(m, l[id])
	return m


## 치우침을 곱할 배로: 0이면 그 구역의 min, 1이면 max
func factor(zone_id: String, n: Dictionary) -> float:
	return lerpf(float(D.zones[zone_id].min), float(D.max), skew(zone_id, n))


## 미리 알리는 소식이 나올 만큼 치우쳤는가
func is_high(zone_id: String, n: Dictionary) -> bool:
	return factor(zone_id, n) >= float(D.warn)


## 올 문턱에 곱할 배. 어제 미리 알리지 않았으면 1을 넘지 않음(고칠 틈 없이 더 자주 오지는 않게)
func chance_factor(zone_id: String, n: Dictionary, told: bool) -> float:
	var f := factor(zone_id, n)
	return f if told else minf(f, 1.0)


## 어제의 소식이 이 구역의 불청객을 말했는가
static func told_in(news: Variant, warn_id: String) -> bool:
	return news is Array and news.any(func(o): return o is Dictionary and str(o.get("id")) in [warn_id, "intruder"])


## 누가 오는가. 난수는 하나만 뽑음(전의 r.pick 과 같은 횟수)
func pick(zone_id: String, n: Dictionary, r: Rng) -> String:
	var l := lean(zone_id, n)
	var sum := 0.0
	for id in l:
		sum += float(l[id]) + 0.05
	var x := r.next() * sum
	var last := ""
	for id in l:
		last = id
		x -= float(l[id]) + 0.05
		if x < 0.0:
			break
	return last


## 많아서 탓인 땅: 셋 넘게 있고 치우침에 blameMin 넘게 더한 것. 많이 더한 차례로 둘까지. 없으면 []
func blame(zone_id: String, n: Dictionary, id: String = "") -> Array:
	var z: Dictionary = D.zones[zone_id]
	var got := []
	for t in z.names:
		if Rules.g(n, t) < 3.0:
			continue
		var d := 0.0
		for x in ([id] if id in z.ids else z.ids):
			d = maxf(d, _by_tiles({t: z.tiles[x][t]}, n))
		if d >= float(D.blameMin):
			got.append([d, t])
	Num.stable_sort(got, func(a, b): return b[0] - a[0])
	return got.slice(0, 2).map(func(x): return x[1])


## 들어온 아침에 부름: 까닭을 그 아침의 땅으로 남김
func came(zone_id: String, n: Dictionary, id: String, day: int) -> void:
	_why[zone_id] = [id, day, blame(zone_id, n, id)]


## 지금 와 있는 불청객의 까닭 땅. day 는 들어온 날(지난 날 수 - days)
func blame_now(zone_id: String, n: Dictionary, id: String, day: int) -> Array:
	var w = _why.get(zone_id)
	return w[2] if w is Array and w[0] == id and w[1] == day else blame(zone_id, n, id)


## 글 한 줄. key 는 why, fix. 탓인 땅이 없으면 keyNone 의 글. 구역에 따로 적은 글(바닷가)이 있으면 그것을 먼저 씀
func _say(key: String, zone_id: String, tiles: Array, pair: String) -> String:
	var z: Dictionary = D.zones[zone_id]
	var k := key + "None" if tiles.is_empty() else key
	var t := str(z.get("text", {}).get(k, D.text[k]))
	return t % Text.josa(Text.join_names(tiles.map(func(x): return z.names[x])), pair) if t.contains("%s") else t


## 들어온 까닭 한 줄
func why_text(zone_id: String, tiles: Array) -> String:
	return _say("why", zone_id, tiles, "이/가")


## 걷어 낸 뒤의 한 줄: 무엇을 줄이면 덜 오는가
func fix_text(zone_id: String, tiles: Array) -> String:
	return _say("fix", zone_id, tiles, "을/를")


## 미리 알리는 소식 한 줄. 바닷가는 줄이라고 하지 않음(펄은 게와 도요새의 집)
func warn_text(zone_id: String, n: Dictionary) -> String:
	var z: Dictionary = D.zones[zone_id]
	var tiles := blame(zone_id, n)
	return str(z.warn) if tiles.is_empty() or z.has("text") else str(z.warn) + " " + fix_text(zone_id, tiles)
