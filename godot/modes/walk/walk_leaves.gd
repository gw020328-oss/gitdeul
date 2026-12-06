class_name WalkLeaves
extends RefCounted
## 눈높이의 잎과 가지. 줄기만 막으면 소나무, 전나무, 참나무 곁에서 눈(카메라)이 잎 속에 들어감(12월 3일 보고).
## 땅(G2)이 깔아 둔 나무 모형(Scatter 의 MultiMesh)을 그대로 읽어, 줄기 둘레에서 눈높이 띠(0.6~1.75m)에 퍼진 가지의 반지름을 잼.
## 땅의 파일은 고치지 않음. 걷는 몸(WalkBody.push_out)이 이 둘레를 줄기처럼 막음.
##
## - 나무로 치는 것: 그 자리에 가는 막힘(줄기, 반지름 0.5m 이하)이 있고 키가 1.6m 넘는 모형. 집, 바위, 탐조대는 치지 않음
## - 반지름은 모형의 꼭짓점을 높이 24칸으로 나눠 칸마다 가장 먼 가로 거리를 재 둠(모형마다 한 번)
## - 칸이 바뀌거나 땅을 다시 지으면(WalkMode._nav_dirty) 다시 읽음

const BAND_LO := 0.6  # 앉은 눈높이(0.76m)보다 조금 아래
const BAND_HI := 1.75  # 선 눈높이(1.35m)에 흔들림과 위로 보는 몫을 더함
const TRUNK_MAX := 0.5  # 이보다 굵은 막힘(집, 큰 바위)은 나무로 치지 않음. 바닷가 해송의 줄기 막힘이 0.48m까지
const TRUNK_NEAR := 0.3  # 모형의 자리와 막힘이 이만큼 안이면 같은 나무
const TALL := 1.6
const BINS := 24
const CELL := 4.0

var world  # WorldRoot
## 칸(4m) -> [Vector3(x, z, 반지름)]
var grid := {}
var count := 0
var widest := 0.0
## 참이면 다음에 물을 때(near) 다시 읽음
var dirty := true
static var _profiles := {}  # Mesh -> {lo, hi, r: PackedFloat32Array}


func _init(w) -> void:
	world = w


## 다시 읽음. 땅이 없거나 흩뿌림이 없으면 비워 둠
func rebuild() -> void:
	dirty = false
	grid.clear()
	count = 0
	widest = 0.0
	if world == null or not is_instance_valid(world):
		return
	var sc = world.get("scatter")
	if sc == null:
		return
	# 판의 칸: 땅이 남겨 둔 목록(cell_items: 칸 -> [[이름, Transform3D, Color]])
	var items = sc.get("cell_items")
	if items is Dictionary:
		for k in items:
			for it in items[k]:
				_one(sc, String(it[0]), it[1])
	# 둘레: 목록이 남지 않아 MultiMesh 의 버퍼에서 읽음(화면 없이 돌면 비어 있을 수 있음)
	var ring = sc.get("ring_root")
	if ring is Node:
		for n in (ring as Node).find_children("*", "MultiMeshInstance3D", true, false):
			_read(n as MultiMeshInstance3D)


func _read(mmi: MultiMeshInstance3D) -> void:
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null or mm.instance_count == 0:
		return
	var buf := mm.buffer
	var stride := buf.size() / mm.instance_count if mm.instance_count > 0 else 0
	if stride < 12:
		return
	var base := mmi.global_transform
	for i in mm.instance_count:
		var o := i * stride
		var b := Basis(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]), Vector3(buf[o + 2], buf[o + 6], buf[o + 10]))
		_add_tree(_profile(mm.mesh), base * Transform3D(b, Vector3(buf[o + 3], buf[o + 7], buf[o + 11])))


func _one(sc, nm: String, xf: Transform3D) -> void:
	var meshes = sc.get("meshes")
	var m = meshes.get(nm) if meshes is Dictionary else null
	if m is Mesh:
		_add_tree(_profile(m), xf)


func _add_tree(pf: Dictionary, xf: Transform3D) -> void:
	if pf.is_empty():
		return
	var sy := xf.basis.y.length()
	if sy < 1e-4 or (float(pf.hi) - float(pf.lo)) * sy < TALL:
		return
	var o := xf.origin
	var trunk := _trunk_at(o.x, o.z)
	if trunk < 0.0:
		return
	var side := maxf(xf.basis.x.length(), xf.basis.z.length())
	var r := _reach(pf, BAND_LO / sy, BAND_HI / sy) * side
	if r <= trunk + 0.02:
		return
	_add(Vector3(o.x, o.z, r))


## 그 자리의 줄기 반지름(없으면 -1)
func _trunk_at(x: float, z: float) -> float:
	var best := -1.0
	for s: Vector3 in world.solids_near(x, z):
		if s.z <= TRUNK_MAX and Vector2(s.x - x, s.y - z).length() < TRUNK_NEAR:
			best = maxf(best, s.z)
	return best


func _add(v: Vector3) -> void:
	var k := Vector2i(floori(v.x / CELL), floori(v.y / CELL))
	if not grid.has(k):
		grid[k] = []
	grid[k].append(v)
	count += 1
	widest = maxf(widest, v.z)


## 모형 바닥에서 lo~hi(모형 단위) 높이에 퍼진 가장 먼 가로 거리
static func _reach(pf: Dictionary, lo: float, hi: float) -> float:
	var r: PackedFloat32Array = pf.r
	var h0: float = pf.lo
	var step: float = (float(pf.hi) - h0) / BINS
	var out := 0.0
	for b in BINS:
		var y0 := h0 + step * b
		var y1 := y0 + step
		if y1 >= h0 + lo and y0 <= h0 + hi:
			out = maxf(out, r[b])
	return out


static func _profile(m: Mesh) -> Dictionary:
	if _profiles.has(m):
		return _profiles[m]
	var pts := PackedVector3Array()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			pts.append_array(arr[Mesh.ARRAY_VERTEX])
	var pf := {}
	if pts.size() > 0:
		var lo := INF
		var hi := -INF
		for p in pts:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
		var r := PackedFloat32Array()
		r.resize(BINS)
		var step := maxf(1e-5, (hi - lo) / BINS)
		for p in pts:
			var b := clampi(int((p.y - lo) / step), 0, BINS - 1)
			r[b] = maxf(r[b], Vector2(p.x, p.z).length())
		pf = {"lo": lo, "hi": hi, "r": r}
	_profiles[m] = pf
	return pf


## p 둘레의 잎 둘레들(가장 넓은 잎 반지름에 pad 를 더한 거리 안의 칸)
func near(x: float, z: float, pad: float = 0.3) -> Array:
	if dirty:
		rebuild()
	var reach := widest + pad
	var out := []
	if grid.is_empty():
		return out
	var k0 := floori((x - reach) / CELL)
	var k1 := floori((x + reach) / CELL)
	var j0 := floori((z - reach) / CELL)
	var j1 := floori((z + reach) / CELL)
	for i in range(k0, k1 + 1):
		for j in range(j0, j1 + 1):
			var g = grid.get(Vector2i(i, j))
			if g != null:
				out.append_array(g)
	return out
