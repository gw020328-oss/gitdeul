class_name StreamScatter
extends RefCounted
## 봄 냇가에 무엇을 어디에 놓나. 웹 판 world3d.js(615df0a)의 willow, brookBush, brookRock, brookBloom, brookCell,
## brookCherry, genFieldCell 의 냇가 몫, 징검다리를 옮김. 놓을 목록만 내고 그리는 것은 땅의 흩뿌림(MultiMesh)이 함.
##
## 목록 한 줄: [물건 이름, Transform3D(미터), Color(물건 빛깔에 곱함)]. 흩뿌림(Scatter)과 같은 꼴.
## 물건은 그림 방향 세션이 만든 assets/props/stream/*.glb(12월 6일 b053ee3). 이름과 크기는 그 manifest.json.
## 판의 물건은 판을 줄여 그린 풍경이라 칸에 맞춘 크기, 둘레의 들(31m 안쪽)은 실제 크기(들녘과 같은 약속).

const U := 2.7
const DIR := "res://assets/props/stream/"

## 물건: glb 이름 -> 멀면 끄는 거리의 갈래, 그림자, 실제 키(m, manifest 의 셋째 값)
## 마을 집의 세 꼴. 이웃한 집끼리 다른 꼴이 되게 차례로 돌려 씀
const HOUSES := ["village_house", "village_house_b", "village_house_c"]

const PROPS := {
	"willow": {"vis": "big", "shadow": true, "h": 5.22},
	"cherry_tree": {"vis": "big", "shadow": true, "h": 4.87},
	"spring_bush": {"vis": "mid", "shadow": true, "h": 0.93},
	"river_grass": {"vis": "small", "shadow": false, "h": 0.38},
	"wildflower": {"vis": "small", "shadow": false, "h": 0.42},
	"pebbles": {"vis": "small", "shadow": false, "h": 0.09},
	"river_rock": {"vis": "mid", "shadow": true, "h": 0.45},
	"stepping_stone": {"vis": "mid", "shadow": false, "h": 0.29},
	"bank_sedge": {"vis": "mid", "shadow": false, "h": 0.9},
	"weir": {"vis": "big", "shadow": true, "h": 0.57},
	"fishway": {"vis": "big", "shadow": true, "h": 0.44},
	# 쉴 자리(어느 구역에나 있는 아이템)의 표시: 여름 숲의 샛길 막이 모형을 빌려 씀(사람이 들어가지 않는 자리. 들녘 푯말은 눈이 얹혀 있어 안 씀).
	# 3차 회의, 나영: 놓아도 보이는 게 없음
	"rest_post": {"vis": "mid", "shadow": true, "h": 0.75, "path": "res://assets/props/forest/path_block.glb"},
	"village_house": {"vis": "big", "shadow": true, "h": 2.94},
	"village_house_b": {"vis": "big", "shadow": true, "h": 3.4},
	"village_house_c": {"vis": "big", "shadow": true, "h": 2.52},
}

var land: StreamLand
var height_fn: Callable  # (x, z) 땅 단위 -> 높이(땅 단위)
var density := 1.0
## 세 구역의 땅(GD-0)이 더한 풀과 들꽃 무리의 양(world_tier.gd 의 cover. 폰 0이라 폰은 예전 그대로)
var cover := 1.0
## 걸어서 못 지나가는 것: 칸 열쇠 -> [Vector3(x, z, 반지름) 미터]. 둘레의 큰 것(extras)은 "ring"
var solids := {}
## 나무 위에 앉는 자리: 칸 열쇠 -> [Vector3 미터]
var perches := {}


func _init(l: StreamLand, hf: Callable, dens := 1.0) -> void:
	land = l
	height_fn = hf
	density = dens


static func props() -> Dictionary:
	var out := {}
	for nm in PROPS:
		out[nm] = {"path": PROPS[nm].get("path", DIR + nm + ".glb"), "vis": PROPS[nm].vis, "shadow": PROPS[nm].shadow}
	return out


# ---------------------------------------------------------------- 도우미

func _rng(key: String, k: int) -> WorldNoise.NoiseRng:
	return WorldNoise.NoiseRng.new(WorldNoise.hash_str(key) * 31 + k)


## 칸 안의 아무 곳(웹 판 rndIn)
func _rnd_in(key: String, r: WorldNoise.NoiseRng, margin := 0.06) -> Vector2:
	var c := WorldHex.center_k(key)
	var k := 1.0 - margin
	for i in 12:
		var dx := (r.next() * 2.0 - 1.0) * WorldHex.R * 0.866
		var dz := (r.next() * 2.0 - 1.0) * WorldHex.R
		if WorldHex.at_k(c.x + dx / k, c.y + dz / k) == key:
			return Vector2(c.x + dx, c.y + dz)
	return c


func _h(p: Vector2) -> float:
	return height_fn.call(p.x, p.y)


## 자리는 땅 단위, 크기는 배율(1 이면 glb 의 실제 크기)
func _put(list: Array, nm: String, p: Vector2, y: float, yaw: float, sc: Vector3, col := Color(1, 1, 1)) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(sc)
	list.append([nm, Transform3D(b, Vector3(p.x * U, y * U, p.y * U)), col])


func _solid(key: String, p: Vector2, r_m: float) -> void:
	if not solids.has(key):
		solids[key] = []
	solids[key].append(Vector3(p.x * U, p.y * U, r_m))


func _pick(r: WorldNoise.NoiseRng, a: Array) -> Color:
	return a[mini(int(r.next() * a.size()), a.size() - 1)]


## 키가 h_m 미터가 되는 배율
static func fit(nm: String, h_m: float) -> float:
	return h_m / float(PROPS[nm].h)


func _n(base: float) -> int:
	return int(round(base * density))


## 더한 것(cover)의 개수
func _nc(base: float) -> int:
	return int(round(base * density * cover))


## 풀밭을 빽빽하게(GD-0 세 구역의 땅. PC 만): 풀 포기를 더하고, 들꽃은 고르게 흩지 않고 한두 무리로 모음.
## 난수는 따로 뽑아(씨앗 k) 예전 것의 자리가 바뀌지 않음. ok 는 그 자리에 놓아도 되는지(둘레의 길, 물 따위를 거름)
func _cover(list: Array, key: String, k: int, grass_n: float, bloom_p: float, s := 1.0, ok := Callable()) -> void:
	if cover <= 0.0:
		return
	var r := _rng(key, k)
	for a in _nc(grass_n):
		var p := _rnd_in(key, r)
		if ok.is_valid() and not ok.call(p):
			continue
		_grass(list, p, r, s * (0.8 + r.next() * 0.4))
	if r.next() < bloom_p:
		var c0 := _rnd_in(key, r, 0.2)
		for a in _nc(4.0 + r.next() * 5.0):
			var p := c0 + Vector2(r.next() - 0.5, r.next() - 0.5) * (0.12 + r.next() * 0.16)
			if WorldHex.at_k(p.x, p.y) != key or (ok.is_valid() and not ok.call(p)):
				continue
			_bloom(list, p, r)


# ---------------------------------------------------------------- 물건 하나씩

## 버드나무. s 는 웹 판의 크기(판 1.5~2.1, 둘레 1.6~2.2). real 이면 둘레의 실제 크기
func _willow(list: Array, key: String, p: Vector2, s: float, r: WorldNoise.NoiseRng, real: bool) -> void:
	var by := _h(p) - 0.01
	if by < land.wl + 0.02:
		return
	var h_m := (4.4 + s) if real else s * 0.5 * U * 1.25
	var sc := fit("willow", h_m) * (0.94 + r.next() * 0.12)
	_put(list, "willow", p, by, r.next() * TAU, Vector3(sc, sc, sc), StreamLooks.LEAF[mini(int(r.next() * 3), 2)].lerp(Color(1, 1, 1), 0.7))
	_solid(key, p, 0.25 * sc)
	if not perches.has(key):
		perches[key] = []
	perches[key].append(Vector3(p.x * U, by * U + h_m * 0.62, p.y * U))


func _cherry(list: Array, key: String, p: Vector2, r: WorldNoise.NoiseRng) -> void:
	var by := _h(p) - 0.01
	if by < land.wl + 0.02:
		return
	var sc := fit("cherry_tree", 4.0 + r.next() * 1.2)
	_put(list, "cherry_tree", p, by, r.next() * TAU, Vector3(sc, sc, sc))
	_solid(key, p, 0.22 * sc)


## 덤불. s 는 대략의 반지름(땅 단위)
func _bush(list: Array, p: Vector2, s: float, r: WorldNoise.NoiseRng, yellow := false) -> void:
	var h := _h(p)
	if h < land.wl + 0.02:
		return
	var sc := s * U / 0.8
	var col := Color(1.25, 1.1, 0.55) if yellow else (Color(1, 1, 1) if r.next() < 0.7 else Color(0.82, 0.88, 0.8))
	_put(list, "spring_bush", p, h - 0.004, r.next() * TAU, Vector3(sc, sc * (0.8 + r.next() * 0.3), sc), col)


func _rock(list: Array, key: String, p: Vector2, s: float, r: WorldNoise.NoiseRng, block := false) -> void:
	var h := _h(p)
	var sc := s * U / 0.5
	_put(list, "river_rock", p, h - 0.01, r.next() * TAU, Vector3(sc, sc * (0.8 + r.next() * 0.4), sc), _pick(r, StreamLooks.STONE).lerp(Color(1, 1, 1), 0.5))
	if block and sc > 0.45:
		_solid(key, p, 0.45 * sc)


func _grass(list: Array, p: Vector2, r: WorldNoise.NoiseRng, s := 1.0, col := Color(1, 1, 1)) -> void:
	var h := _h(p)
	if h < land.wl + 0.012:
		return
	var sc := (0.55 + r.next() * 0.45) * s
	_put(list, "river_grass", p, h - 0.004, r.next() * TAU, Vector3(sc, sc * (0.8 + r.next() * 0.4), sc), col)


## 들꽃 포기: 노랑(민들레), 하양(냉이), 보라(제비꽃)가 섞임. glb 의 빛깔에 곱함
func _bloom(list: Array, p: Vector2, r: WorldNoise.NoiseRng) -> void:
	var h := _h(p)
	if h < land.wl + 0.015:
		return
	var q := r.next()
	var col := Color(1, 1, 1) if q < 0.5 else (Color(1.1, 1.05, 0.7) if q < 0.8 else Color(0.95, 0.88, 1.1))
	var sc := 0.6 + r.next() * 0.5
	_put(list, "wildflower", p, h - 0.004, r.next() * TAU, Vector3(sc, sc, sc), col)


# ---------------------------------------------------------------- 판의 칸

## 판의 칸 하나에 놓을 것. veg 는 StreamLooks.LOOKS 의 것, items 는 그 칸의 아이템 묶음
func board_cell(key: String, tile: String, items: Dictionary = {}) -> Array:
	var list := []
	solids.erase(key)
	perches.erase(key)
	var r := _rng(key, 5)
	var c := WorldHex.center_k(key)
	var veg: String = StreamLooks.LOOKS.get(tile, StreamLooks.LOOKS["bank"]).veg
	match veg:
		"meadow":
			for a in _n(9):
				_grass(list, _rnd_in(key, r), r)
			for a in _n(3):
				_bloom(list, _rnd_in(key, r), r)
			for a in 2:
				var p := _rnd_in(key, r, 0.15)
				if r.next() < 0.55:
					_bush(list, p, 0.045 + r.next() * 0.04, r)
				else:
					_rock(list, key, p, 0.025 + r.next() * 0.035, r)
			_cover(list, key, 21, 10.0, 0.6)
		"willow":
			for a in 3:
				_willow(list, key, _rnd_in(key, r, 0.28), 1.5 + r.next() * 0.6, r, false)
			for a in _n(7):
				_grass(list, _rnd_in(key, r), r, 1.0, Color(0.85, 0.95, 0.8))
			for a in _n(2):
				_bloom(list, _rnd_in(key, r), r)
			_cover(list, key, 21, 9.0, 0.3)
			if items.get("bankgrass", false):
				for a in 3:
					var p := _rnd_in(key, r, 0.2)
					var sc := 0.8 + r.next() * 0.3
					_put(list, "bank_sedge", p, _h(p) - 0.005, r.next() * TAU, Vector3(sc, sc, sc))
		"pebble":
			for a in _n(6):
				var p := _rnd_in(key, r, 0.08)
				var sc := 0.7 + r.next() * 0.5
				_put(list, "pebbles", p, _h(p) - 0.005, r.next() * TAU, Vector3(sc, sc, sc), StreamLooks.pebble(r.next(), 0.42 + r.next() * 0.14).lerp(Color(1, 1, 1), 0.55))
		"crop":
			# 봄 논밭: 줄지어 선 어린 보리. 줄은 칸 안에서 한 방향
			var ang := r.next() * PI
			var dir := Vector2(cos(ang), sin(ang))
			var side := Vector2(-dir.y, dir.x)
			for row in range(-2, 3):
				for k in range(-2, 3):
					var p := c + side * row * 0.17 + dir * (k * 0.17 + (r.next() - 0.5) * 0.05)
					if WorldHex.at_k(p.x, p.y) == key:
						_grass(list, p, r, 0.8, Color(0.8, 1.0, 0.75))
		"hut":
			# 사람(1.7m)보다 뚜렷이 높은 집 한 채(키 약 2.9m). 칸 폭이 2.9m라 두 채는 못 들어감. 처마가 낮은 village_house_c 는 키우면 칸을 넘어 뺌.
			# 난수는 전처럼 여섯 번 뽑아 같은 칸의 다른 것이 안 바뀌게 함
			var ax := r.next() * PI
			var hi := int(r.next() * HOUSES.size()) % 2
			var sc := 0.84 + r.next() * 0.03
			var face := 0.675 + (r.next() - 0.5) * 0.3  # 가꾸는 화면의 카메라 쪽
			r.next()
			r.next()
			var p := c - Vector2(sin(face), cos(face)) * 0.15 + Vector2(cos(ax), sin(ax)) * 0.02
			_put(list, HOUSES[hi], p, _h(p) - 0.01, face, Vector3(sc, sc, sc))
			_solid(key, p, 1.4 * sc)
		"weir":
			var b := land.brook.at(c.x, c.y)
			var yaw := atan2(b.fx, b.fz)  # 보는 흐름을 가로지름
			_put(list, "weir", c, maxf(_h(c), land.wl - 0.02) - 0.02, yaw, Vector3.ONE)
			if items.get("fishway", false):
				var side := Vector2(-b.fz, b.fx) * 0.36
				_put(list, "fishway", c + side, maxf(_h(c + side), land.wl - 0.05) - 0.01, yaw, Vector3.ONE)
	list.append_array(_brook_cell(key, tile, r, c))
	_shore_pebbles(list, key, 6.0)
	if items.get("rest", false):
		_rest_post(list, key, c)
	return list


## 물가의 자갈밭(PC 만, GD-0 세 구역의 땅): 땅이 자갈 빛인 자리(StreamLand.shore_stones)의 물가 띠에 잔자갈과 작은 돌을 둠. 물가의 선이 곧게 보이지 않게
func _shore_pebbles(list: Array, key: String, n: float) -> void:
	if cover <= 0.0:
		return
	var r := _rng(key, 27)
	for a in _nc(n):
		var p := _rnd_in(key, r, 0.02)
		var sc := 0.55 + r.next() * 0.5
		var yaw := r.next() * TAU
		var q := r.next()
		var b := land.brook.at(p.x, p.y)
		var e: float = float(b.ad) - float(b.hw)
		if e < -0.08 or e > 0.3 or StreamLand.shore_stones(p.x, p.y) < 0.5:
			continue
		var h := _h(p)
		if q < 0.25 and e > 0.0:
			_rock(list, key, p, 0.02 + r.next() * 0.025, r)
		else:
			_put(list, "pebbles", p, maxf(h, land.wl - 0.05) - 0.005, yaw, Vector3(sc, sc * 0.8, sc), StreamLooks.pebble(q, 0.42 + r.next() * 0.14).lerp(Color(1, 1, 1), 0.5))


## 쉴 자리 칸: 칸 가장자리 쪽에 낮은 막이 하나. 물 칸이면 물속에 박혀 섬. 다른 것의 난수를 바꾸지 않게 따로 뽑음
func _rest_post(list: Array, key: String, c: Vector2) -> void:
	var r := _rng(key, 9)
	var ang := r.next() * TAU
	var p := c + Vector2(cos(ang), sin(ang)) * 0.3
	if WorldHex.at_k(p.x, p.y) != key:
		p = c
	var h := maxf(_h(p), land.wl - 0.04)
	_put(list, "rest_post", p, h - 0.01, ang + PI / 2.0, Vector3(0.7, 0.7, 0.7))


## 판의 칸 안을 지나는 물줄기: 바닥의 자갈, 그리고 깊은 물과 여울이 아니면 네 칸에 한 번 건너는 징검다리 (웹 판 brookCell)
func _brook_cell(key: String, tile: String, r: WorldNoise.NoiseRng, c: Vector2) -> Array:
	var list := []
	var b := land.brook.at(c.x, c.y)
	if b.ad > 0.7:
		return list
	var deep := tile == "pool"
	var n := _n(10.0 if tile == "riffle" else 4.0)
	for a in n:
		var p := _rnd_in(key, r, 0.02)
		var h := _h(p)
		if h > land.wl - 0.02 or h < land.wl - 0.14:
			continue
		var sc := 0.45 + r.next() * 0.4
		_put(list, "pebbles", p, h - 0.004, r.next() * TAU, Vector3(sc, sc * 0.8, sc), StreamLooks.pebble(r.next(), 0.38 + r.next() * 0.2).lerp(Color(1, 1, 1), 0.45))
	var q := WorldHex.parse(key).x
	if deep or tile == "riffle" or tile == "weir" or posmod(q, 4) != 1:
		return list
	var x0 := c.x + (r.next() - 0.5) * 0.3
	var z0 := land.brook.z_at(x0)
	var bs := land.brook.at(x0, z0)
	for k in range(-2, 3):
		var p := Vector2(x0 - bs.fz * k * 0.17 + (0.03 if k % 2 else -0.03), z0 + bs.fx * k * 0.17)
		if WorldHex.at_k(p.x, p.y) != key:
			continue
		var sc := 0.5 + r.next() * 0.1
		_put(list, "stepping_stone", p, maxf(_h(p), land.wl - 0.06) - 0.02, k * 0.8 + r.next(), Vector3(sc, sc, sc), _pick(r, StreamLooks.STONE).lerp(Color(1, 1, 1), 0.6))
	return list


# ---------------------------------------------------------------- 둘레의 들

## 둘레의 들 한 칸(판 밖의 칸 열쇠). 실제 크기. far 이면 큰 나무를 빼고 성기게
func field_cell(key: String, far := false) -> Array:
	var list := []
	solids.erase(key)
	perches.erase(key)
	var c := WorldHex.center_k(key)
	var rc := c.length()
	if rc > land.field_r + 1.4:
		return list
	var r := _rng(key, 9)
	var dens := density * (0.5 if far else 1.0)
	for a in int(round(9 * dens)):
		var p := _rnd_in(key, r)
		land.field_at(p.x, p.y)
		match land.fo_kind:
			"meadow", "levee":
				if land.fo_path > 0.5:
					continue
				if r.next() < 0.2:
					_bloom(list, p, r)
				_grass(list, p, r, 1.2)
			"barley":
				_grass(list, p, r, 1.1, Color(0.8, 1.0, 0.72))
			"gravel":
				if r.next() < 0.6:
					var sc := 0.8 + r.next() * 0.6
					_put(list, "pebbles", p, _h(p) - 0.005, r.next() * TAU, Vector3(sc, sc, sc), StreamLooks.pebble(r.next(), 0.5 + r.next() * 0.1).lerp(Color(1, 1, 1), 0.55))
	# 더한 풀과 들꽃 무리(PC 만): 풀밭과 둑 비탈에만, 길 위는 빼고
	var meadow_ok := func(p: Vector2) -> bool:
		land.field_at(p.x, p.y)
		return land.fo_kind in ["meadow", "levee"] and land.fo_path < 0.4
	_cover(list, key, 23, 8.0 * (0.5 if far else 1.0), 0.45, 1.2, meadow_ok)
	# 물가의 새 풀(물줄기 바로 곁)
	for a in int(round(3 * dens)):
		var p := _rnd_in(key, r)
		var b := land.brook.at(p.x, p.y)
		if b.ad > b.hw and b.ad < b.hw + 0.22 and _h(p) > land.wl + 0.01:
			var sc := 0.9 + r.next() * 0.3
			_put(list, "bank_sedge", p, _h(p) - 0.005, r.next() * TAU, Vector3(sc, sc, sc))
	_shore_pebbles(list, key, 10.0 * (0.5 if far else 1.0))
	# 물가 풀을 더(PC 만): 물가 띠를 따라 풀 포기와 물가 사초가 섞임. 자갈이 드러난 자리(땅의 _dress 와 같은 잡음)는 비움
	if cover > 0.0:
		var rs := _rng(key, 25)
		for a in _nc(8.0 * (0.5 if far else 1.0)):
			var p := _rnd_in(key, rs)
			var bb := land.brook.at(p.x, p.y)
			if bb.ad < bb.hw + 0.03 or bb.ad > bb.hw + 0.3 or _h(p) < land.wl + 0.01:
				continue
			if StreamLand.shore_stones(p.x, p.y) > 0.5:
				continue
			if rs.next() < 0.35:
				var sc := 0.7 + rs.next() * 0.4
				_put(list, "bank_sedge", p, _h(p) - 0.005, rs.next() * TAU, Vector3(sc, sc, sc))
			else:
				_grass(list, p, rs, 1.2)
	land.field_at(c.x, c.y)
	var kind := land.fo_kind
	var path := land.fo_path
	var b := land.brook.at(c.x, c.y)
	var lz := StreamBrook.lev_z(c.x)
	var dl := absf(absf(c.y - lz) - land.lc)
	if not far and b.ad > b.hw + 0.5 and b.ad < b.hw + 1.7 and path < 0.2 and r.next() < 0.3:
		_willow(list, key, _rnd_in(key, r, 0.25), 1.6 + r.next() * 0.6, r, true)  # 물가의 버드나무
	if not far and dl > 0.5 and dl < 1.0 and absf(c.y - lz) < land.lc and path < 0.2 and r.next() < 0.45:
		_cherry(list, key, _rnd_in(key, r, 0.3), r)  # 둑 아래의 벚나무
	if kind == "levee" and r.next() < 0.5:
		for a in 2:
			var p := _rnd_in(key, r, 0.2)
			land.field_at(p.x, p.y)
			if land.fo_kind == "levee" and land.fo_path <= 0.5:
				_bush(list, p, (0.07 + r.next() * 0.04) * 0.75, r, true)  # 둑 비탈의 개나리
	for a in int(round(2 * dens + 0.4)):
		var p := _rnd_in(key, r, 0.1)
		land.field_at(p.x, p.y)
		if land.fo_path > 0.3 or land.fo_kind in ["flood", "river"]:
			continue
		if land.fo_kind == "gravel":
			_rock(list, key, p, 0.03 + r.next() * 0.05, r, true)
		elif r.next() < 0.55:
			_bush(list, p, 0.05 + r.next() * 0.05, r)
		else:
			_rock(list, key, p, 0.025 + r.next() * 0.04, r, true)
	return list


## 칸과 상관없는 둘레의 것: 판 밖 첫 여울의 징검다리, 둑 너머 마을
func extras() -> Array:
	var list := []
	var r := WorldNoise.NoiseRng.new(77 + 6)
	var bx := land.stones.x
	var b := land.brook.at(bx, land.brook.z_at(bx))
	var n := ceili((b.hw + 0.35) / 0.22)
	for k in range(-n, n + 1):
		var p := Vector2(bx - b.fz * k * 0.22 + (0.04 if k % 2 else -0.04) * b.fx, land.brook.z_at(bx) + b.fx * k * 0.22)
		_put(list, "stepping_stone", p, maxf(_h(p), land.wl - 0.05) - 0.01, k * 0.7, Vector3.ONE, _pick(r, StreamLooks.STONE).lerp(Color(1, 1, 1), 0.6))
	var v := land.village
	var h0 := int(r.next() * HOUSES.size())
	for i in int(v.n):
		var a: float = v.a + (i - (v.n - 1) / 2.0) * 0.14 + (r.next() - 0.5) * 0.05
		var rr: float = v.r + (r.next() - 0.5) * 0.8
		var p := Vector2(cos(a), sin(a)) * rr
		_put(list, HOUSES[(h0 + i) % HOUSES.size()], p, _h(p) - 0.01, -a + PI / 2.0 + (r.next() - 0.5) * 0.4, Vector3.ONE * (0.95 + r.next() * 0.1))
		_solid("ring", p, 1.4)
	return list
