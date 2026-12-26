class_name Scatter
extends Node3D
## 땅 위에 작은 것과 큰 것을 흩뿌림. 무엇을 어디에 놓을지는 구역(world/zones/<구역>/zone.gd 의 board_cell, field_cell, extras, far)이 정하고,
## 여기는 그것을 MultiMesh 로 묶어 그리는 틀과 도우미(put, rnd_in, tuft, stone, bag_put, bag_add, uv)를 둠.
##
## - 같은 물건은 MultiMesh 하나로 한 번에 그림. Mobile 렌더러는 저절로 묶어 그리지 않아서 직접 묶음(설계 7장)
## - 판(칸)의 것: 물건마다 MultiMesh 하나. 칸을 바꾸면 그 칸과 이웃 칸의 것만 다시 정하고 버퍼를 다시 씀
## - 둘레의 것: 12m 조각마다 물건마다 하나. 작은 것은 보이는 거리(visibility range)로 멀면 끔. 걷는 화면에서만 보임
## - 흩뿌림 양은 품질 단계의 scatter, 먼 것의 거리는 far(core/quality.gd)
## - 자리는 땅 단위로 정하고 미터로 바꿔 놓음(Terrain.U)

const U := Terrain.U
const CHUNK := 12.0  # 둘레 조각의 한 변(m)
## 겨울 들녘 나무와 덤불의 여러 꼴. 첫째 꼴이 놓일 때 자리마다 꼴·키·기울기를 섞음
const TREE_VARIANTS := {
	"snow_pine": ["snow_pine", "snow_pine_b", "snow_pine_c"],
	"bare_tree": ["bare_tree", "bare_tree_b", "bare_tree_c"],
	"bush": ["bush", "bush_b"],
	"pine_far": ["pine_far"],
}

var terrain: Terrain
## 흩뿌릴 물건: 이름 -> {path, vis, shadow} (구역의 props)
var props := {}
var density := 1.0
var vis_end := {"small": 36.0, "mid": 70.0, "big": 200.0, "far": 0.0, "grass": 50.0}
var shadows := true
var meshes := {}
var _prop_nm: ImageTexture = null
var cell_items := {}  # 판의 칸 열쇠 -> [[이름, Transform3D, Color], ...]
var board_mmi := {}  # 이름 -> MultiMeshInstance3D
var board_root: Node3D
var ring_root: Node3D
## 둘레의 큰 것(vis "big")의 그림자만 물건마다 한 덩이로 그리는 것(폰. world_tier.gd 의 shadow_merge). ring_root 밖에 둠(걷는 화면이 ring_root 의 나무를 읽음)
var ring_shadow_root: Node3D
var shadow_merge := 0
var far_root: Node3D
## 가꾸는 화면에서만 보이는 둘레의 것(GD-0 세 구역의 땅. 구역의 tend_extras). 품질 단계의 tend_trees 가 참일 때만 채움
var tend_root: Node3D
var tend_trees := false
## 세 구역의 땅(GD-0)이 더한 땅 위의 작은 것의 양(world_tier.gd 의 cover. 폰 0). 구역이 density 에 또 곱해 씀
var cover := 1.0
## 걸어서 못 지나가는 것: Vector3(x, z, 반지름) 미터. 판의 것은 칸마다, 둘레의 것은 한 목록 (G4가 씀)
var board_solids := {}
var ring_solids: Array[Vector3] = []
## 나무 위에 앉는 자리(웹 판 W3.trees): 칸 열쇠 -> [Vector3 미터]
var perches := {}
## 놓는 것(DecorProps)이 설 자리: 칸 열쇠 -> [자리(미터), 반지름(미터)]. 그 안의 나무와 풀을 뺌
var clearings := {}
## 앉을 자리의 가지 방향(라디안): 칸 열쇠 -> [float], perches 와 같은 차례. 구역이 줄 때만 있음
var perch_yaw := {}
## 줄기에 매달릴 자리: 칸 열쇠 -> [Transform3D(미터). y 축이 줄기의 바깥, z 축이 위]. 구역(숲)이 줄 때만 있음
var clings := {}
var counts := {}


func setup(t: Terrain, q: Dictionary) -> void:
	terrain = t
	density = float(q.get("scatter", 1.0))
	cover = float(q.get("cover", 1.0))
	tend_trees = bool(q.get("tend_trees", false))
	shadows = bool(q.get("shadows", true))
	shadow_merge = int(q.get("shadow_merge", 0))
	var far: float = q.get("far", 200.0)
	# 작은 것을 끄는 거리는 먼 것의 거리에 맞춰 줄임 (폰 낮음 60m면 작은 것 18m)
	# grass: 위에서 본 풀 융단(GD-0, 들녘). 작은 것보다 조금 멀리(폰 보통 36m, PC 50m)
	vis_end = {"small": clampf(far * 0.18, 16.0, 44.0), "mid": clampf(far * 0.38, 30.0, 90.0), "big": far, "far": 0.0, "grass": clampf(far * 0.3, 22.0, 50.0)}
	props = t.zone.props()
	# 나무·덤불의 추가 꼴(_b, _c)이 같은 폴더에 있으면 함께 등록
	for base_nm in TREE_VARIANTS:
		if not props.has(base_nm) or not props[base_nm].has("path"):
			continue
		var dir: String = String(props[base_nm]["path"]).get_base_dir() + "/"
		for vnm in TREE_VARIANTS[base_nm]:
			if vnm == base_nm or props.has(vnm):
				continue
			var vp: String = dir + vnm + ".glb"
			if ResourceLoader.exists(vp):
				var vp_cfg: Dictionary = props[base_nm].duplicate()
				vp_cfg["path"] = vp
				props[vnm] = vp_cfg
	if _prop_nm == null:
		_prop_nm = WorldTex.prop_normal()
	for nm in props:
		if nm == "wire":
			continue
		if not meshes.has(nm):
			# 코드로 지은 그물(대역 물건)은 mesh 로, glb 는 path 로
			meshes[nm] = props[nm]["mesh"] if props[nm].has("mesh") else _load_mesh(props[nm]["path"], nm)
			if not t.snowy and not props[nm].has("mesh"):
				meshes[nm] = PropLook.bare(meshes[nm], nm)
		if props[nm].get("fade", false):
			_set_fade(nm)
		PropLook.set_rich(meshes[nm], bool(q.get("rich", true)))
	if not meshes.has("wire"):
		var bm := BoxMesh.new()
		bm.size = Vector3(1, 1, 1)
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color("3d3640")
		wm.roughness = 1.0
		bm.material = wm
		meshes["wire"] = bm


## fade 가 참인 물건(들녘의 작은 풀): 조각을 끄는 거리보다 조각 반 대각선만큼 앞에서 셰이더가 풀을 땅으로 눌러 사라지게 함.
## 조각이 갑자기 꺼지는 것이 보이지 않음. 걷는 화면에서만(set_walk)
func _set_fade(nm: String) -> void:
	var mat := (meshes[nm] as Mesh).surface_get_material(0) as ShaderMaterial
	if mat == null:
		return
	var e: float = props[nm].get("end", vis_end.get(props[nm].get("vis", "small"), 36.0))
	var half: float = float(props[nm].get("chunk", CHUNK)) * 0.7072
	var f1 := maxf(e - half, 8.0)
	mat.set_shader_parameter("fade_far", f1)
	mat.set_shader_parameter("fade_near", f1 * 0.6)


## 걷는 화면이면 fade 가 참인 물건을 멀리서 눌러 사라지게 함. 가꾸는 화면은 판 전체가 보여야 하므로 끔
func set_walk(walk: bool) -> void:
	for nm in props:
		if props[nm].get("fade", false) and meshes.has(nm):
			var mat := (meshes[nm] as Mesh).surface_get_material(0) as ShaderMaterial
			if mat != null:
				mat.set_shader_parameter("fade_on", 1.0 if walk else 0.0)


## 가꾸는 화면(GD-0 넓은 땅 위의 가꿀 구역)에서는 둘레의 큰 것(실제 크기의 나무, 전봇대, 곤포, 탐조대, 집)을 숨김.
## 판의 물건은 풍경을 줄여 그린 크기라, 위에서 내려다보면 둘레의 실제 크기 물건 곁에서 판이 장난감처럼 작아 보이고 앞쪽 큰 나무가 칸을 가림.
## 풀, 돌, 덤불, 갈대 같은 작은 것과 중간 것, 먼 숲(far_root)은 그대로 둠. 걷는 화면은 다 보임
## light 가 참이면(폰의 가꾸는 화면) 둘레의 풀 융단과 작은 것도 숨기고, 남은 것은 그림자를 드리우지 않음.
## 내려다보는 거리에서 둘레의 작은 풀과 덤불 그림자는 거의 보이지 않고(땅에 마른 풀 깔개가 그려져 있음), 그리기 횟수가 줄어듦
func set_ring_big(show: bool, light := false) -> void:
	if ring_root == null:
		return
	for c in ring_root.get_children():
		if not c is GeometryInstance3D:
			continue
		var g := c as GeometryInstance3D
		var vis := str(g.get_meta("vis", ""))
		if vis == "big":
			g.visible = show
		elif vis == "small" or vis == "grass":
			g.visible = show or not light
		if not g.has_meta("shadow"):
			g.set_meta("shadow", g.cast_shadow)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if light and not show else g.get_meta("shadow")
	if ring_shadow_root != null:
		ring_shadow_root.visible = show
	if tend_root != null:
		tend_root.visible = not show and not light


## glb 에서 그물을 꺼내고, 재질을 무광으로(빛을 부드럽게 감싸고 반짝임 없이) 맞춤.
## 12월 7일부터 재질은 PropLook 의 셰이더(바람에 흔들림, 밑동 그늘). 빛을 받는 방식은 같음
func _load_mesh(path: String, nm := "") -> Mesh:
	var sc: Node = (load(path) as PackedScene).instantiate()
	var mi := _find_mesh(sc)
	var m: Mesh = mi.mesh.duplicate() if mi else BoxMesh.new()
	sc.free()
	for s in m.get_surface_count():
		var mat := m.surface_get_material(s) as BaseMaterial3D
		if mat == null:
			continue
		if mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_texture == null and mat.vertex_color_use_as_albedo:
			m.surface_set_material(s, PropLook.material(mat, nm, m.get_aabb(), _prop_nm))
			continue
		mat = mat.duplicate()
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.roughness = 1.0
		m.surface_set_material(s, mat)
	return m


func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r:
			return r
	return null


# ---------------------------------------------------------------- 짓기

func build_all() -> void:
	for c in get_children():
		c.free()
	board_mmi.clear()
	cell_items.clear()
	board_solids.clear()
	ring_solids.clear()
	perches.clear()
	perch_yaw.clear()
	clings.clear()
	counts.clear()
	board_root = Node3D.new()
	board_root.name = "Board"
	add_child(board_root)
	ring_root = Node3D.new()
	ring_root.name = "Ring"
	add_child(ring_root)
	far_root = Node3D.new()
	far_root.name = "Far"
	add_child(far_root)
	tend_root = Node3D.new()
	tend_root.name = "Tend"
	tend_root.visible = false
	add_child(tend_root)
	ring_shadow_root = null
	if shadow_merge > 0 and shadows:
		ring_shadow_root = Node3D.new()
		ring_shadow_root.name = "RingShadow"
		add_child(ring_shadow_root)
	for k in terrain.tiles:
		cell_items[k] = _cleared(k, terrain.zone.board_cell(self, k))
	_fill_board()
	var bag := {}
	for ci in terrain.cells.size():
		if terrain.cell_in[ci] == 0:
			terrain.zone.field_cell(self, terrain.cell_keys[ci], bag)
	terrain.zone.extras(self, bag)
	_fill_chunks(bag, ring_root)
	var fb := {}
	terrain.zone.far(self, fb)
	_fill_chunks(fb, far_root)
	if tend_trees:
		var tb := {}
		terrain.zone.tend_extras(self, tb)
		if not tb.is_empty():
			_fill_chunks(tb, tend_root)


## 칸이 바뀌었을 때: 그 칸과 이웃 칸만 다시 정함
func update_board(keys: PackedStringArray) -> void:
	var set := {}
	for k in keys:
		set[k] = true
		for nb in WorldHex.neighbors(k):
			if terrain.tiles.has(nb):
				set[nb] = true
	for k in set:
		cell_items[k] = _cleared(k, terrain.zone.board_cell(self, k))
	_fill_board()


## 놓는 것이 설 자리의 나무와 풀을 뺌. 뺀 나무의 막힘과 앉는 자리도 함께 뺌
func _cleared(k: String, list: Array) -> Array:
	if not clearings.has(k):
		return list
	var at: Vector2 = clearings[k][0]
	var rad: float = clearings[k][1]
	var gone: Array[Vector2] = []
	var out := []
	for it in list:
		var o: Vector3 = it[1].origin
		if Vector2(o.x, o.z).distance_to(at) < rad:
			gone.append(Vector2(o.x, o.z))
		else:
			out.append(it)
	var near := func(p: Vector2) -> bool: return gone.any(func(g: Vector2) -> bool: return g.distance_to(p) < 0.3)
	board_solids[k] = (board_solids.get(k, []) as Array).filter(func(v: Vector3) -> bool: return not near.call(Vector2(v.x, v.y)))
	var ps: Array = perches.get(k, [])
	var ys: Array = perch_yaw.get(k, [])
	var ps2: Array[Vector3] = []
	var ys2: Array[float] = []
	for i in ps.size():
		if not near.call(Vector2(ps[i].x, ps[i].z)):
			ps2.append(ps[i])
			if i < ys.size():
				ys2.append(ys[i])
	if perches.has(k):
		perches[k] = ps2
		perch_yaw[k] = ys2
	if clings.has(k):
		clings[k] = (clings[k] as Array).filter(func(t: Transform3D) -> bool: return not near.call(Vector2(t.origin.x, t.origin.z)))
	return out


func put(list: Array, nm: String, x: float, y: float, z: float, yaw: float, sc: Vector3, col := Color(1, 1, 1), tilt := Vector2.ZERO) -> void:
	var b := Basis(Vector3.UP, yaw)
	if tilt != Vector2.ZERO:
		b = b * Basis(Vector3.RIGHT, tilt.x) * Basis(Vector3.FORWARD, tilt.y)
	b = b * Basis.from_scale(sc)
	list.append([nm, Transform3D(b, Vector3(x * U, y * U, z * U)), col])


## 칸 안의 아무 곳 (웹 판 rndIn)
func rnd_in(key: String, r: WorldNoise.NoiseRng, margin := 0.06) -> Vector2:
	var c := WorldHex.center_k(key)
	var k := 1.0 - margin
	for i in 12:
		var dx := (r.next() * 2.0 - 1.0) * WorldHex.R * 0.866
		var dz := (r.next() * 2.0 - 1.0) * WorldHex.R
		if WorldHex.at_k(c.x + dx / k, c.y + dz / k) == key:
			return Vector2(c.x + dx, c.y + dz)
	return c


## 땅 높이(땅 단위)
func h_at(p: Vector2) -> float:
	return terrain.sample_u(p.x, p.y)


## 마른 풀 포기 하나. kind: "dry" 둑과 풀밭, "stub" 논의 그루터기, "marsh" 습지
func tuft(list: Array, p: Vector2, r: WorldNoise.NoiseRng, kind: String, s := 1.0) -> void:
	var h := h_at(p)
	if h < terrain.wl + 0.012:
		return
	var sc: float
	var col: Color
	match kind:
		"stub":
			sc = (0.42 + r.next() * 0.2) * s
			col = Color(0.92 + r.next() * 0.08, 0.87 + r.next() * 0.06, 0.74 + r.next() * 0.06)
		"marsh":
			sc = (0.6 + r.next() * 0.3) * s
			col = Color(0.78 + r.next() * 0.06, 0.82 + r.next() * 0.06, 0.64)
		_:
			sc = (0.6 + r.next() * 0.45) * s
			col = Color(0.88 + r.next() * 0.09, 0.86 + r.next() * 0.08, 0.78 + r.next() * 0.08)
	put(list, "grass_tuft", p.x, h - 0.004, p.y, r.next() * TAU, Vector3(sc, sc * (0.8 + r.next() * 0.45), sc), col, Vector2((r.next() - 0.5) * 0.25, (r.next() - 0.5) * 0.25))


func stone(list: Array, p: Vector2, r: WorldNoise.NoiseRng, s := 1.0) -> void:
	var sc := (0.5 + r.next() * 0.9) * s
	var t := 0.9 + r.next() * 0.2
	put(list, "stone_small", p.x, h_at(p) - 0.01, p.y, r.next() * TAU, Vector3(sc, sc * (0.7 + r.next() * 0.5), sc), Color(t, t, t * 1.02))


func _fill_board() -> void:
	var by := {}
	for k in cell_items:
		var pine_seen := 0
		for it in cell_items[k]:
			var nm: String = it[0]
			var out_it: Array = it
			if TREE_VARIANTS.has(nm):
				var keep_first := (nm == "snow_pine" and pine_seen == 0)
				if nm == "snow_pine":
					pine_seen += 1
				out_it = _vary_tree(it, keep_first)
				nm = out_it[0]
			if not by.has(nm):
				by[nm] = []
			by[nm].append(out_it)
	for nm in board_mmi.keys():
		if not by.has(nm):
			board_mmi[nm].multimesh.instance_count = 0
	for nm in by:
		var mmi: MultiMeshInstance3D = board_mmi.get(nm)
		if mmi == null:
			mmi = _new_mmi(nm, "Board_" + nm, false)
			board_root.add_child(mmi)
			board_mmi[nm] = mmi
		_write(mmi.multimesh, by[nm])
	counts["board"] = _count(by)


func _count(by: Dictionary) -> int:
	var c := 0
	for nm in by:
		c += by[nm].size()
	return c


func _new_mmi(nm: String, node_name: String, use_range: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = meshes[nm]
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	var p: Dictionary = props[nm]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (shadows and p["shadow"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if use_range:
		# 끄는 거리: 물건의 end(m)가 있으면 그것, 없으면 vis 갈래(품질 단계가 정함). begin 이 있으면 그보다 가까울 때도 끔
		# (가까운 나무와 먼 나무를 갈아 끼울 때. 둘을 같은 거리로 맞물리게 줌)
		var e: float = p.get("end", vis_end.get(p.get("vis", "big"), 0.0))
		if e > 0.0:
			mmi.visibility_range_end = e
		var b: float = p.get("begin", 0.0)
		if b > 0.0:
			mmi.visibility_range_begin = b
	return mmi


## [이름, Transform3D, Color] 목록을 MultiMesh 버퍼 하나로 씀 (하나씩 넣는 것보다 훨씬 빠름)
## 풀 포기(PropLook.GROUND_TINT)는 놓인 자리의 땅 빛깔 쪽으로 빛깔을 기울임(GD-0 look-soft). 짓는 때 한 번 셈하므로 그리는 몫은 그대로
func _write(mm: MultiMesh, list: Array) -> void:
	var buf := PackedFloat32Array()
	buf.resize(list.size() * 16)
	var o := 0
	for it in list:
		var t: Transform3D = it[1]
		var c: Color = it[2]
		var gk: float = PropLook.ground_tint(it[0])
		if gk > 0.0 and terrain != null:
			c = _ground_tinted(it[0], c, t.origin, gk)
		var b := t.basis
		buf[o] = b.x.x; buf[o + 1] = b.y.x; buf[o + 2] = b.z.x; buf[o + 3] = t.origin.x
		buf[o + 4] = b.x.y; buf[o + 5] = b.y.y; buf[o + 6] = b.z.y; buf[o + 7] = t.origin.y
		buf[o + 8] = b.x.z; buf[o + 9] = b.y.z; buf[o + 10] = b.z.z; buf[o + 11] = t.origin.z
		buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = c.a
		o += 16
	mm.instance_count = list.size()
	if list.size() > 0:
		mm.buffer = buf


## 그물의 고른 빛깔(sRGB, 꼭짓점 빛깔 x 재질 빛깔). 풀 포기가 땅 빛깔을 이어받을 때의 바탕
var _mesh_avg := {}


func _avg_color(nm: String) -> Color:
	if _mesh_avg.has(nm):
		return _mesh_avg[nm]
	var sum := Vector3.ZERO
	var cnt := 0
	var m: Mesh = meshes.get(nm)
	if m != null:
		for si in m.get_surface_count():
			var arr := m.surface_get_arrays(si)
			var cols = arr[Mesh.ARRAY_COLOR]
			var mat := m.surface_get_material(si)
			var alb := Color(1, 1, 1)
			if mat is ShaderMaterial:
				alb = (mat as ShaderMaterial).get_shader_parameter("albedo")
			if cols is PackedColorArray:
				for cc in cols:
					sum += Vector3(cc.r * alb.r, cc.g * alb.g, cc.b * alb.b)
					cnt += 1
	var a := Color(sum.x / cnt, sum.y / cnt, sum.z / cnt) if cnt > 0 else Color(0.5, 0.5, 0.5)
	_mesh_avg[nm] = a
	return a


## c 를 (땅 빛깔 / 그물의 고른 빛깔) 쪽으로 k 만큼. 그물 안의 밝고 어두운 결(밑동, 끝)은 남고 빛깔의 결이 땅을 따름
func _ground_tinted(nm: String, c: Color, origin: Vector3, k: float) -> Color:
	var g := terrain.color_at_u(origin.x / U, origin.z / U)
	var a := _avg_color(nm)
	var r := Vector3(g.r / maxf(a.r, 0.02), g.g / maxf(a.g, 0.02), g.b / maxf(a.b, 0.02))
	r = r.clamp(Vector3.ONE * 0.4, Vector3.ONE * 2.6)
	return Color(c.r * lerpf(1.0, r.x, k), c.g * lerpf(1.0, r.y, k), c.b * lerpf(1.0, r.z, k), c.a)


## bag: "이름|조각x|조각z" -> 목록. 조각마다 MultiMesh 하나
## 폰(shadow_merge)의 둘레는 큰 것의 그림자를 조각마다 그리지 않고, 물건마다 판 가운데서 본 방향(shadow_merge 갈래)으로 모은 덩이(그림자만)로 그림.
## 큰 것은 끄는 거리(먼 것의 거리, 폰 보통 120m)가 해 그림자 거리(걷는 화면 56m)보다 멀어 조각이 꺼진 채 그림자만 남는 일이 없음.
## 같은 그물과 재질이라 그림자 꼴은 같음(덩이가 커서 먼 나무도 가까운 LOD 로 드리움). 숲의 그림자 그리기가 30번쯤 줆
func _fill_chunks(bag: Dictionary, parent: Node3D) -> void:
	var total := 0
	var merged := {}
	for key in bag:
		var parts: PackedStringArray = key.split("|")
		var nm := parts[0]
		var mmi := _new_mmi(nm, "%s_%s_%s" % [nm, parts[1], parts[2]], true)
		mmi.set_meta("vis", str(props.get(nm, {}).get("vis", "small")))
		parent.add_child(mmi)
		_write(mmi.multimesh, bag[key])
		total += bag[key].size()
		if parent == ring_root and ring_shadow_root != null and _shadow_mergeable(nm) and mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for it in bag[key]:
				var o: Vector3 = (it[1] as Transform3D).origin
				var sec := int(floorf((atan2(o.z, o.x) + PI) / TAU * shadow_merge)) % shadow_merge
				var mk := "%s|%d" % [nm, sec]
				if not merged.has(mk):
					merged[mk] = []
				merged[mk].append(it)
	for mk in merged:
		var nm: String = mk.split("|")[0]
		var sh := _new_mmi(nm, mk.replace("|", "_"), false)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		ring_shadow_root.add_child(sh)
		_write(sh.multimesh, merged[mk])
	counts[parent.name] = total
	counts[parent.name + "_nodes"] = bag.size()


func _shadow_mergeable(nm: String) -> bool:
	var p: Dictionary = props.get(nm, {})
	return str(p.get("vis", "small")) == "big" and not p.has("end") and not p.has("begin")


## chunk 를 주면 그 조각 크기(m)로, 없으면 물건의 chunk(없으면 12m)
func bag_put(bag: Dictionary, nm: String, x: float, y: float, z: float, yaw: float, sc: Vector3, col := Color(1, 1, 1), tilt := Vector2.ZERO, chunk := 0.0) -> void:
	var tmp := []
	put(tmp, nm, x, y, z, yaw, sc, col, tilt)
	var it: Array = _vary_tree(tmp[0], false) if TREE_VARIANTS.has(nm) else tmp[0]
	var vnm: String = it[0]
	var ch: float = chunk if chunk > 0.0 else float(props.get(vnm, {}).get("chunk", CHUNK))
	var t: Transform3D = it[1]
	var k := "%s|%d|%d" % [vnm, floori(t.origin.x / ch), floori(t.origin.z / ch)]
	if not bag.has(k):
		bag[k] = []
	bag[k].append(it)


## [이름, Transform3D(미터), Color] 목록을 둘레의 12m 조각에 나눠 넣음
func bag_add(bag: Dictionary, list: Array) -> void:
	for it in list:
		var out_it: Array = _vary_tree(it, false) if TREE_VARIANTS.has(it[0]) else it
		var t: Transform3D = out_it[1]
		var ch: float = props.get(out_it[0], {}).get("chunk", CHUNK)
		var k := "%s|%d|%d" % [out_it[0], floori(t.origin.x / ch), floori(t.origin.z / ch)]
		if not bag.has(k):
			bag[k] = []
		bag[k].append(out_it)


## 나무와 덤불의 꼴·키·기울기를 자리에 따라 자연스럽게 섞음(cell_items 원본은 건드리지 않음)
func _vary_tree(it: Array, keep_base: bool) -> Array:
	var nm: String = it[0]
	var xf: Transform3D = it[1]
	var col: Color = it[2]
	var o := xf.origin
	var h1 := WorldNoise.hash2(floorf(o.x * 3.7) + 13.0, floorf(o.z * 3.7) + 29.0)
	var h2 := WorldNoise.hash2(floorf(o.x * 5.3) + 41.0, floorf(o.z * 5.3) + 7.0)
	var h3 := WorldNoise.hash2(floorf(o.x * 7.1) + 67.0, floorf(o.z * 7.1) + 19.0)
	var h4 := WorldNoise.hash2(floorf(o.x * 11.3) + 3.0, floorf(o.z * 11.3) + 53.0)
	var vnm := nm
	if not keep_base:
		var pool: Array = []
		for cand in TREE_VARIANTS[nm]:
			if meshes.has(cand):
				pool.append(cand)
		if pool.size() > 1:
			vnm = pool[mini(int(h1 * pool.size()), pool.size() - 1)]
	var max_tilt := 0.08 if nm == "snow_pine" else (0.10 if nm == "bare_tree" else (0.07 if nm == "pine_far" else 0.12))
	var sy_k := 1.0 if nm == "pine_far" else lerpf(0.90, 1.12, h2)
	var sx_k := 1.0 if nm == "pine_far" else lerpf(0.90, 1.08, h3)
	var tx := (h3 - 0.5) * 2.0 * max_tilt
	var tz := (h4 - 0.5) * 2.0 * max_tilt
	var b := xf.basis * Basis(Vector3.RIGHT, tx) * Basis(Vector3.FORWARD, tz) * Basis.from_scale(Vector3(sx_k, sy_k, sx_k))
	return [vnm, Transform3D(b, o), col]


## 구역이 바라보는 쪽 좌표(u 앞, v 옆)에서 땅 자리로(땅 단위)
func uv(u: float, v: float) -> Vector2:
	return Vector2(u * terrain.ca - v * terrain.sa, u * terrain.sa + v * terrain.ca)


