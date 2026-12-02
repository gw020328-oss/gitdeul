class_name Hex
extends RefCounted
## 육각형 칸의 셈(웹 판 GD.hex). 뾰족한 쪽이 위아래를 보는 육각형이고 칸의 자리는 (q, r).
## 가운데가 (0,0)이고 둘레로 한 겹씩 늘어남. 세 겹이면 37칸. 칸의 열쇠는 "q,r" 글.
## 땅 위의 자리(x, z)는 칸 크기 Cfg의 hexR(0.62)을 씀.

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
static var SQ3 := sqrt(3.0)


static func R() -> float:
	return Cfg.num("hexR")


static func key(q: int, r: int) -> String:
	return str(q) + "," + str(r)


static func parse(k: String) -> Vector2i:
	var i := k.find(",")
	return Vector2i(k.substr(0, i).to_int(), k.substr(i + 1).to_int())


## 칸의 가운데(땅 위 x, z)
static func center(q: int, r: int) -> Vector2:
	var rr := R()
	return Vector2(SQ3 * rr * (q + r / 2.0), 1.5 * rr * r)


## 위와 같되 64비트 실수 둘로(규칙 쪽에서 웹 판과 비트까지 같게 쓸 때)
static func center_f(q: int, r: int) -> Array:
	var rr := R()
	return [SQ3 * rr * (float(q) + float(r) / 2.0), 1.5 * rr * float(r)]


static func center_k(k: String) -> Vector2:
	var p := parse(k)
	return center(p.x, p.y)


static func dist(q: int, r: int) -> float:
	return (absi(q) + absi(r) + absi(q + r)) / 2.0


static func dist_k(k: String) -> float:
	var p := parse(k)
	return dist(p.x, p.y)


## 땅 위의 한 점이 어느 칸인가
static func at(x: float, z: float) -> Vector2i:
	var rr := R()
	var qf := (SQ3 / 3.0 * x - z / 3.0) / rr
	var rf := (2.0 / 3.0 * z) / rr
	var sf := -qf - rf
	var q := Num.js_round(qf)
	var r := Num.js_round(rf)
	var s := Num.js_round(sf)
	var dq := absf(q - qf)
	var dr := absf(r - rf)
	var ds := absf(s - sf)
	if dq > dr and dq > ds:
		q = -r - s
	elif dr > ds:
		r = -q - s
	return Vector2i(int(q), int(r))


static func at_k(x: float, z: float) -> String:
	var p := at(x, z)
	return key(p.x, p.y)


static func neighbors(k: String) -> Array[String]:
	var p := parse(k)
	var out: Array[String] = []
	for d in DIRS:
		out.append(key(p.x + d.x, p.y + d.y))
	return out


## n번째 겹의 칸들. 왼쪽 아래에서 시작
static func ring(n: int) -> Array[String]:
	if n == 0:
		return ["0,0"]
	var out: Array[String] = []
	var q := -n
	var r := n
	for d in 6:
		for i in n:
			out.append(key(q, r))
			q += DIRS[d].x
			r += DIRS[d].y
	return out


static func disk(n: int) -> Array[String]:
	var out: Array[String] = []
	for i in n + 1:
		out.append_array(ring(i))
	return out


## 가운데에서 가장 먼 꼭짓점까지
static func extent(rings: int) -> float:
	return R() * (1.5 * rings + 1.0)


## 화면(지도, 작은 그림)에 쓸 육각형의 꼭짓점. flat이면 납작한 쪽이 위
static func corners(cx: float, cy: float, rad: float, flat: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := PI / 180.0 * (60 * i + (0 if flat else 30))
		pts.append(Vector2(cx + rad * cos(a), cy + rad * sin(a)))
	return pts
