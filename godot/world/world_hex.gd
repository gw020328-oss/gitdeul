class_name WorldHex
extends RefCounted
## 육각 칸의 셈 (웹 판 util.js의 GD.hex). 뾰족한 쪽이 위아래, 칸의 자리는 (q, r), 열쇠는 웹 판과 같은 글 "q,r".
## 자리는 웹 판의 땅 단위(1 = 2.7m)로 셈함. 미터로 바꾸는 것은 Terrain.U.
## G1의 Hex가 서면 그쪽으로 바꿔도 됨(같은 셈).

const R := 0.62  # 칸의 크기(가운데에서 꼭짓점까지, 땅 단위). config.js hexR
const SQ3 := 1.7320508075688772
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]


static func key(q: int, r: int) -> String:
	return "%d,%d" % [q, r]


static func parse(k: String) -> Vector2i:
	var i := k.find(",")
	return Vector2i(int(k.substr(0, i)), int(k.substr(i + 1)))


static func center(q: int, r: int) -> Vector2:
	return Vector2(SQ3 * R * (q + r / 2.0), 1.5 * R * r)


static func center_k(k: String) -> Vector2:
	var p := parse(k)
	return center(p.x, p.y)


static func dist(q: int, r: int) -> int:
	return (absi(q) + absi(r) + absi(q + r)) / 2


static func dist_k(k: String) -> int:
	var p := parse(k)
	return dist(p.x, p.y)


## 땅 위의 한 점(땅 단위)이 어느 칸인가
static func at(x: float, z: float) -> Vector2i:
	var qf := (SQ3 / 3.0 * x - z / 3.0) / R
	var rf := (2.0 / 3.0 * z) / R
	var sf := -qf - rf
	var q := roundi(qf)
	var r := roundi(rf)
	var s := roundi(sf)
	var dq := absf(q - qf)
	var dr := absf(r - rf)
	var ds := absf(s - sf)
	if dq > dr and dq > ds:
		q = -r - s
	elif dr > ds:
		r = -q - s
	return Vector2i(q, r)


static func at_k(x: float, z: float) -> String:
	var p := at(x, z)
	return key(p.x, p.y)


static func neighbors(k: String) -> PackedStringArray:
	var p := parse(k)
	var out := PackedStringArray()
	for d in DIRS:
		out.append(key(p.x + d.x, p.y + d.y))
	return out


## n번째 겹의 칸들 (웹 판과 같은 차례)
static func ring(n: int) -> Array[Vector2i]:
	if n == 0:
		return [Vector2i.ZERO]
	var out: Array[Vector2i] = []
	var q := -n
	var r := n
	for d in 6:
		for i in n:
			out.append(Vector2i(q, r))
			q += DIRS[d].x
			r += DIRS[d].y
	return out


static func disk(n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in n + 1:
		out.append_array(ring(i))
	return out


## 가운데에서 가장 먼 꼭짓점까지(땅 단위)
static func extent(rings: int) -> float:
	return R * (1.5 * rings + 1.0)
