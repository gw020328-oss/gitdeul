class_name WalkWalls
extends RefCounted
## 땅(G2)이 막힘(Scatter 의 board_solids, ring_solids)을 두지 않은 구조물의 벽과 기둥. 12월 7일 보고: 탐조대를 걸어서 통과함.
## 땅의 파일은 고치지 않고, 깔아 둔 모형(판의 cell_items, 둘레의 MultiMesh 버퍼)의 자리와 방향을 읽어 모형마다 정한 모양을 놓음.
## 걷는 몸(WalkBody.push_out), 길 찾기(WalkNav, ok_spot 을 거쳐), 처음 자리의 눈앞(WalkView)이 함께 씀.
##
## - 탐조대(bird_hide): 양옆 벽과 판을 보는 앞벽(창이 난 벽). 뒤는 트여 있어 들머리가 됨.
##   안(가운데에서 0.69m, world.hide_at)에 들어가 관측하는 규칙은 그대로
## - 정자(pavilion, 판의 칸): 네 기둥만. 마루 가운데(0.81m)에 들어가 관측하는 규칙은 그대로
## - 울타리(fence): 한 칸 2m 의 가로대. 볏단(straw_sheaves), 솟대(sotdae), 푯말(sign_post), 소금 더미(salt_pile): 둥근 막힘
## - 정자의 마루(윗면 0.43m x 배율)에 올라서면 눈높이를 마루만큼 올림(floor_y. WalkMode 가 씀)
## - 덤불은 몸이 지나가되 처음 자리를 고를 때 눈앞을 가리는 것으로 침(view_only)
## - 같은 자리에 땅이 이미 둥근 막힘을 두었으면(나중에 G2가 넣으면) 둥근 것은 겹쳐 놓지 않음
## - 칸이 바뀌거나 땅을 다시 지으면(WalkMode._nav_dirty) 다시 읽음

const CELL := 4.0
## 모형 이름 -> 모형 자리(배율 1, 미터)의 조각들 [ax, az, bx, bz, 반지름]. a 와 b 가 같으면 둥근 기둥
## 수치는 모형의 꼭짓점에서 잼(탐조대: 옆벽 x ±1.07~1.15, 앞벽 z 0.89~1.0, 뒤는 모서리 기둥뿐)
const SHAPES := {
	"bird_hide": [[-1.11, -1.0, -1.11, 0.95, 0.05], [1.11, -1.0, 1.11, 0.95, 0.05], [-1.15, 0.945, 1.15, 0.945, 0.06]],
	"pavilion": [[-0.98, -0.98, -0.98, -0.98, 0.12], [0.98, -0.98, 0.98, -0.98, 0.12], [-0.98, 0.98, -0.98, 0.98, 0.12], [0.98, 0.98, 0.98, 0.98, 0.12]],
	"fence": [[-1.0, 0.0, 1.0, 0.0, 0.06]],
	"straw_sheaves": [[0.0, 0.0, 0.0, 0.0, 0.35]],
	"straw_sheaves_b": [[0.0, 0.0, 0.0, 0.0, 0.35]],  # 볏단 새 꼴 셋(12월 7일 그래픽 세션). 가로 반지름 0.45~0.62m로 처음 꼴(0.53m)과 비슷함
	"straw_sheaves_c": [[0.0, 0.0, 0.0, 0.0, 0.35]],
	"straw_sheaves_d": [[0.0, 0.0, 0.0, 0.0, 0.35]],
	"sotdae": [[0.0, 0.0, 0.0, 0.0, 0.1]],
	"sign_post": [[0.0, 0.0, 0.0, 0.0, 0.1]],
	"salt_pile": [[0.0, 0.0, 0.0, 0.0, 0.7]],
	"tree_hide": [[-0.9, -0.9, -0.9, -0.9, 0.1], [0.9, -0.9, 0.9, -0.9, 0.1], [-0.9, 0.9, -0.9, 0.9, 0.1], [0.9, 0.9, 0.9, 0.9, 0.1]],  # 숲의 나무 위 관찰대 다리 넷
}
## 몸은 지나가지만 처음 자리의 눈앞(WalkView)은 가리는 것: 이름 -> 모형 배율 1의 반지름(m). 덤불(키 1.2~1.4m)
const VIEW_ONLY := {"bush": 0.6, "forest_bush": 0.9}
## 올라서는 마루: 이름 -> [윗면 높이, 반폭] (모형 배율 1, m). 정자 마루는 판자 윗면 0.43m, 반폭 1.1m(모형의 꼭짓점에서 잼)
const FLOORS := {"pavilion": [0.43, 1.1], "tree_hide": [1.9, 1.05]}  # 숲의 나무 위 관찰대 마루(ForestProps.DECK_TOP, DECK_HALF)
const SAME := 0.3  # 땅의 둥근 막힘이 이만큼 안이면 이미 막혔다고 봄
## 3인칭 카메라가 뚫지 않을 상자(walk_third.gd): 이름 -> 모형 자리(배율 1, m)의 [x0, y0, z0, x1, y1, z1]. 12월 19일 모형의 꼭짓점에서 잼.
## 탐조대: 옆벽(x ±1.1~1.2, 높이 2.15), 앞벽은 창(0.95~1.7m) 아래와 위, 지붕(2.1~2.6m, x ±1.35, z ±1.25). 뒤는 트임.
## 정자: 기둥 넷과 지붕(2.4~3.1m, ±1.75). 나무 위 관찰대: 마루(1.74~1.9m)와 다리. 난간은 낮아 치지 않음
const CAM_BOXES := {
	"bird_hide": [[-1.22, 0.0, -0.97, -1.08, 2.2, 1.02], [1.08, 0.0, -0.97, 1.22, 2.2, 1.02],
		[-1.22, 0.0, 0.88, 1.22, 0.95, 1.02], [-1.22, 1.7, 0.88, 1.22, 2.2, 1.02], [-1.37, 2.08, -1.27, 1.37, 2.6, 1.27]],
	"pavilion": [[-1.1, 0.0, -1.1, -0.86, 2.6, -0.86], [0.86, 0.0, -1.1, 1.1, 2.6, -0.86], [-1.1, 0.0, 0.86, -0.86, 2.6, 1.1],
		[0.86, 0.0, 0.86, 1.1, 2.6, 1.1], [-1.77, 2.38, -1.77, 1.77, 3.1, 1.77]],
	"tree_hide": [[-1.05, 1.66, -1.05, 1.05, 1.9, 1.05], [-1.0, 0.0, -1.0, -0.8, 1.8, -0.8], [0.8, 0.0, -1.0, 1.0, 1.8, -0.8],
		[-1.0, 0.0, 0.8, -0.8, 1.8, 1.0], [0.8, 0.0, 0.8, 1.0, 1.8, 1.0]],
}

var world  # WorldRoot
## 칸(4m) -> [[a: Vector2, b: Vector2, r: float]]
var grid := {}
var count := 0
## 이름 -> 놓은 조각 수(시험과 보고용)
var by_name := {}
## 눈앞만 가리는 둥근 것 [Vector3(x, z, r)]
var view_only: Array[Vector3] = []
## 마루들 [[모형 자리의 역변환 Transform3D, 윗면 높이(m, 모형 단위), 반폭(모형 단위)]]
var floors := []
## 3인칭 카메라가 뚫지 않을 상자들 [{inv: 모형 자리의 역변환, box: AABB(모형 단위), c: Vector2(가운데), r: 위에서 본 둘레 반지름(m), k: 가장 작은 배율}]
var cam_boxes := []
var dirty := true


func _init(w) -> void:
	world = w


func rebuild() -> void:
	dirty = false
	grid.clear()
	count = 0
	by_name.clear()
	view_only.clear()
	floors.clear()
	cam_boxes.clear()
	if world == null or not is_instance_valid(world):
		return
	var sc = world.get("scatter")
	if sc == null:
		return
	var items = sc.get("cell_items")
	if items is Dictionary:
		for k in items:
			for it in items[k]:
				_place(String(it[0]), it[1])
	var ring = sc.get("ring_root")
	if ring is Node:
		for n in (ring as Node).find_children("*", "MultiMeshInstance3D", true, false):
			_read(n as MultiMeshInstance3D)


## 둘레의 MultiMesh: 이름은 "물건_조각x_조각z"(Scatter._fill_chunks)
func _read(mmi: MultiMeshInstance3D) -> void:
	var nm := String(mmi.name)
	var cut := nm.rsplit("_", true, 2)
	if cut.size() < 3 or not (SHAPES.has(cut[0]) or VIEW_ONLY.has(cut[0])):
		return
	var mm := mmi.multimesh
	if mm == null or mm.instance_count == 0:
		return
	var buf := mm.buffer
	var stride := buf.size() / mm.instance_count
	if stride < 12:
		return
	var base := mmi.global_transform
	for i in mm.instance_count:
		var o := i * stride
		var b := Basis(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]), Vector3(buf[o + 2], buf[o + 6], buf[o + 10]))
		_place(cut[0], base * Transform3D(b, Vector3(buf[o + 3], buf[o + 7], buf[o + 11])))


func _place(nm: String, xf: Transform3D) -> void:
	if CAM_BOXES.has(nm):
		var inv := xf.affine_inverse()
		var k := minf(xf.basis.x.length(), minf(xf.basis.y.length(), xf.basis.z.length()))
		for b in CAM_BOXES[nm]:
			var box := AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2]))
			var c3 := xf * box.get_center()
			var side := maxf(xf.basis.x.length(), xf.basis.z.length())
			var r := Vector2(box.size.x, box.size.z).length() * 0.5 * side
			cam_boxes.append({"inv": inv, "box": box, "c": Vector2(c3.x, c3.z), "r": r, "k": maxf(k, 1e-4)})
	if FLOORS.has(nm):
		floors.append([xf.affine_inverse(), float(FLOORS[nm][0]), float(FLOORS[nm][1]), xf])
	var side := maxf(xf.basis.x.length(), xf.basis.z.length())
	if VIEW_ONLY.has(nm):
		view_only.append(Vector3(xf.origin.x, xf.origin.z, float(VIEW_ONLY[nm]) * side))
		return
	if not SHAPES.has(nm):
		return
	for sh in SHAPES[nm]:
		var a3 := xf * Vector3(sh[0], 0.0, sh[1])
		var b3 := xf * Vector3(sh[2], 0.0, sh[3])
		var a := Vector2(a3.x, a3.z)
		var b := Vector2(b3.x, b3.z)
		var r: float = float(sh[4]) * side
		if a.is_equal_approx(b) and _has_solid(a):
			continue
		_add(a, b, r)
		by_name[nm] = int(by_name.get(nm, 0)) + 1


func _has_solid(p: Vector2) -> bool:
	for s: Vector3 in world.solids_near(p.x, p.y):
		if Vector2(s.x, s.y).distance_to(p) < SAME:
			return true
	return false


func _add(a: Vector2, b: Vector2, r: float) -> void:
	var seg := [a, b, r]
	var lo := a.min(b) - Vector2(r, r)
	var hi := a.max(b) + Vector2(r, r)
	for i in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
		for j in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
			var k := Vector2i(i, j)
			if not grid.has(k):
				grid[k] = []
			grid[k].append(seg)
	count += 1


## p 의 둘레 pad 안에 걸칠 수 있는 조각들(같은 조각이 두 번 나올 수 있음)
func near(x: float, z: float, pad: float = 0.3) -> Array:
	if dirty:
		rebuild()
	var out := []
	if grid.is_empty():
		return out
	for i in range(floori((x - pad) / CELL), floori((x + pad) / CELL) + 1):
		for j in range(floori((z - pad) / CELL), floori((z + pad) / CELL) + 1):
			var g = grid.get(Vector2i(i, j))
			if g != null:
				out.append_array(g)
	return out


## 조각 seg 에서 몸(반지름 pr)을 밀어냄
static func push(p: Vector2, seg: Array, pr: float) -> Vector2:
	var a: Vector2 = seg[0]
	var b: Vector2 = seg[1]
	var rr: float = float(seg[2]) + pr
	var q := closest(p, a, b)
	var d := p - q
	var l := d.length()
	if l >= rr:
		return p
	if l > 1e-5:
		return q + d / l * rr
	var ab := b - a
	var nrm := Vector2(-ab.y, ab.x).normalized() if ab.length() > 1e-5 else Vector2(1.0, 0.0)
	return q + nrm * rr


static func closest(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-10:
		return a
	return a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0)


## (x, z)가 마루 위면 그 마루 윗면의 높이(m), 아니면 -INF. 정자 안에서 눈높이를 마루만큼 올릴 때 씀
func floor_y(x: float, z: float) -> float:
	if dirty:
		rebuild()
	var out := -INF
	for f in floors:
		var inv: Transform3D = f[0]
		var xf: Transform3D = f[3]
		var l := inv * Vector3(x, xf.origin.y, z)
		if absf(l.x) <= float(f[2]) and absf(l.z) <= float(f[2]):
			out = maxf(out, (xf * Vector3(0.0, float(f[1]), 0.0)).y)
	return out


## (x, z) 둘레 pad 안에 걸칠 수 있는 카메라 상자들(cam_boxes)
func cam_boxes_near(x: float, z: float, pad: float) -> Array:
	if dirty:
		rebuild()
	var out := []
	var p := Vector2(x, z)
	for b: Dictionary in cam_boxes:
		if p.distance_to(b.c) < float(b.r) + pad:
			out.append(b)
	return out


## 점 q 가 상자(cam_boxes 의 하나)에서 pad(m) 안인가
static func in_box(b: Dictionary, q: Vector3, pad: float) -> bool:
	var l: Vector3 = (b.inv as Transform3D) * q
	return (b.box as AABB).grow(pad / float(b.k)).has_point(l)


## 처음 자리의 눈앞(WalkView)에 넘길 둥근 막힘들: 벽을 0.2m마다 둥근 것으로 나눔. 눈앞만 가리는 덤불도 넣음. [Vector3(x, z, r)]
func circles() -> Array[Vector3]:
	if dirty:
		rebuild()
	var out: Array[Vector3] = view_only.duplicate()
	var seen := {}
	for k in grid:
		for seg in grid[k]:
			var id: int = seg.hash()
			if seen.has(id):
				continue
			seen[id] = true
			var a: Vector2 = seg[0]
			var b: Vector2 = seg[1]
			var n := maxi(1, ceili(a.distance_to(b) / 0.2))
			for i in n + 1:
				var p := a.lerp(b, float(i) / n)
				out.append(Vector3(p.x, p.y, maxf(float(seg[2]), 0.1)))
	return out
