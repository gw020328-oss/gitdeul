class_name WalkLeaves
extends RefCounted
## 눈높이의 잎과 가지. 줄기만 막으면 소나무, 전나무, 참나무 곁에서 눈(카메라)이 잎 속에 들어감(12월 3일 보고).
## 땅(G2)이 깔아 둔 나무 모형(Scatter 의 MultiMesh)을 그대로 읽어, 줄기 둘레에서 띠(0.15~1.75m)에 퍼진 가지의 반지름을 잼.
## 땅의 파일은 고치지 않음. 걷는 몸(WalkBody.push_out)이 이 둘레에 GAP 을 더한 원을 줄기처럼 막음(막대, 키, 누른 곳으로 걷기 모두).
##
## - 나무로 치는 것: 그 자리에 가는 막힘(줄기, 반지름 0.5m 이하)이 있고 키가 1.6m 넘는 모형. 집, 바위, 탐조대는 치지 않음
## - 반지름은 모형의 꼭짓점을 높이 24칸으로 나눠 칸마다 가장 먼 가로 거리를 재 둠(모형마다 한 번)
## - 칸이 바뀌거나 땅을 다시 지으면(WalkMode._nav_dirty) 다시 읽음

## 띠의 아래 끝. 12월 8일 폰 시험: 들녘 눈 소나무의 가장 넓은 아랫가지(눈 덮인 치마)가 무릎 높이(0.25~0.6m)라
## 예전 띠(0.6m부터)가 빠뜨려 몸이 그 위로 들어가고 발밑과 눈앞이 가지와 눈으로 찼음. 땅 바로 위의 풀과 뿌리 꼭짓점은 빼려고 0.15m부터
const BAND_LO := 0.15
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
## 나무 전체의 둘레와 키(3인칭 시점 시험의 카메라 가림, walk_third.gd). 칸(4m) -> [Vector4(x, z, 가장 넓은 반지름, 키)]. 걷는 몸은 쓰지 않음
var crowns := {}
## 나무 전체의 높이별 둘레(3인칭 카메라 가림, walk_third.gd). 칸(4m) -> [{c: Vector2, y0: 모형 바닥의 땅 높이, sy, side, pf: 모형 옆모습, r: 가장 넓은 반지름, top: 꼭대기 높이}].
## 줄기만 드러난 아래(소나무)나 가지 밑으로는 카메라가 지나갈 수 있게 높이마다의 둘레를 씀
var crown_shapes := {}
## 가지 끝에서 몸(반지름 0.23m)을 이만큼 더 떨어뜨림. 눈(카메라)이 가지에 닿을 듯이 붙어 화면이 잎으로 차지 않게.
## 12월 8일에 0, 0.15, 0.2, 0.25, 0.3, 0.5m를 견줌: 숲에서 설 수 있는 땅은 0.2m에서 15% 줄지만 97.8%가 처음 자리에서 이어짐(고치기 전 98.5%)
const GAP := 0.2
## 잎이 땅까지 내려온 작은 침엽수(줄기가 보이지 않는 원뿔): 이름 -> 가지 끝에서 떨어뜨릴 거리(m, GAP 대신).
## 들녘 눈 소나무(키 1.9~2.8m)는 무리 지어 서서, 가지 끝 0.43m 앞에 서면 폰 화면이 원뿔과 눈으로 가득 찼음.
## 0.7m는 아직 화면의 대부분이 가지였고, 1.0m에서 나무 꼭대기와 하늘, 땅이 함께 보임(12월 8일 그림). 들녘은 설 수 있는 땅이 모두 이어진 채임.
## 숲의 전나무(둘레, 키 6~10m)도 잎이 땅까지 내려오지만 0.7m만 줘도 처음 자리와 이어진 땅이 97.8%에서 93.4%로 줄어(길이 끊김) GAP 그대로 둠.
## 이름은 땅(G2)의 모형 이름(판의 cell_items, 둘레 MultiMesh 이름의 앞)
const HEDGE := {"snow_pine": 1.0}
static var _profiles := {}  # Mesh -> {lo, hi, r: PackedFloat32Array}


func _init(w) -> void:
	world = w


## 다시 읽음. 땅이 없거나 흩뿌림이 없으면 비워 둠
func rebuild() -> void:
	dirty = false
	grid.clear()
	crowns.clear()
	crown_shapes.clear()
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
	var nm := String(mmi.name).rsplit("_", true, 2)[0]  # "물건_조각x_조각z"(Scatter._fill_chunks)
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
		_add_tree(_profile(mm.mesh), base * Transform3D(b, Vector3(buf[o + 3], buf[o + 7], buf[o + 11])), nm)


func _one(sc, nm: String, xf: Transform3D) -> void:
	var meshes = sc.get("meshes")
	var m = meshes.get(nm) if meshes is Dictionary else null
	if m is Mesh:
		_add_tree(_profile(m), xf, nm)


func _add_tree(pf: Dictionary, xf: Transform3D, nm: String) -> void:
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
	var ck := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
	if not crowns.has(ck):
		crowns[ck] = []
	var rmax := _reach(pf, 0.0, float(pf.hi) - float(pf.lo)) * side
	crowns[ck].append(Vector4(o.x, o.z, rmax, (float(pf.hi) - float(pf.lo)) * sy))
	if not crown_shapes.has(ck):
		crown_shapes[ck] = []
	crown_shapes[ck].append({"c": Vector2(o.x, o.z), "y0": o.y, "sy": sy, "side": side, "pf": pf, "r": rmax, "top": o.y + float(pf.hi) * sy})
	var r := _reach(pf, BAND_LO / sy, BAND_HI / sy) * side
	if r <= trunk + 0.02:
		return
	_add(Vector3(o.x, o.z, r + float(HEDGE.get(nm, GAP))))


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


## p 둘레 pad 안의 칸에 있는 나무 전체의 둘레와 키(crowns)
func crowns_near(x: float, z: float, pad: float) -> Array:
	if dirty:
		rebuild()
	var out := []
	for i in range(floori((x - pad) / CELL), floori((x + pad) / CELL) + 1):
		for j in range(floori((z - pad) / CELL), floori((z + pad) / CELL) + 1):
			var g = crowns.get(Vector2i(i, j))
			if g != null:
				out.append_array(g)
	return out


## p 둘레 pad 안의 칸에 있는 나무의 높이별 둘레(crown_shapes)
func crown_shapes_near(x: float, z: float, pad: float) -> Array:
	if dirty:
		rebuild()
	var out := []
	for i in range(floori((x - pad) / CELL), floori((x + pad) / CELL) + 1):
		for j in range(floori((z - pad) / CELL), floori((z + pad) / CELL) + 1):
			var g = crown_shapes.get(Vector2i(i, j))
			if g != null:
				out.append_array(g)
	return out


## 나무(crown_shapes 의 하나)가 땅 높이 y 에서 퍼진 가로 반지름(m). 그 높이 칸과 위아래 칸 가운데 가장 넓은 것. 나무 밖의 높이면 0
static func crown_r_at(t: Dictionary, y: float) -> float:
	var pf: Dictionary = t.pf
	var sy: float = t.sy
	var lo: float = pf.lo
	var hi: float = pf.hi
	var my := (y - float(t.y0)) / sy
	if my < lo or my > hi:
		return 0.0
	var step := maxf(1e-5, (hi - lo) / BINS)
	var b := clampi(int((my - lo) / step), 0, BINS - 1)
	var r: PackedFloat32Array = pf.r
	var out := r[b]
	if b > 0:
		out = maxf(out, r[b - 1])
	if b < BINS - 1:
		out = maxf(out, r[b + 1])
	return out * float(t.side)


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
