class_name StreamCam
extends Node3D
## 봄 냇가의 수중 카메라(탐조대 대신. 규원 12월 10일: 수중 카메라는 냇가에 원래 있는 것이라 사지 않음).
##
## - 자리: StreamLand.cams 의 둘(여울 칸 -1,0 과 깊은 물 칸 0,0 곁의 둑). 땅(Terrain.hides)에 넣어 걷는 화면의
##   탐조대 규칙이 그대로 붙음(이웃이 알아채지 않음, 바라보기가 멀리까지 닿음)
## - 모형: 둑의 말뚝과 작은 화면 상자, 물속으로 내린 대와 렌즈. 코드로 지은 둥근 덩이(그림 방향의 glb 가 나오면 바꿈)
## - 물속 창: 그 자리에 서면 화면 오른쪽 아래에 물속을 비추는 창이 뜸. 렌즈 둘레(4m)의 물고기가 보이고,
##   가만히 서서 3.5초 비추면 도감에 적힘(적을 수 없는 이웃이면 "조용히 지켜봤어요"). 곁의 칸(여울, 깊은 물)에 따라 오는 물고기가 다름
## 규칙(점수, 깃듦)은 건드리지 않음. Game.sim.record 와 watched 만 부름(걷는 화면의 바라보기와 같은 길)

const U := 2.7
const NEAR_M := 4.3  # 렌즈에서 이 거리 안의 물고기만 창에 잡힘
const MIN_M := 0.45  # 이보다 가까운 물고기는 창에 그리지 않고 잡지도 않음(렌즈 바로 앞에서 몸이 창을 덮었음)
const FOLLOW_M := 1.6  # 렌즈가 따라 돌아보는 물고기의 거리
const WATCH_SEC := 3.5  # 웹 판 바라보기와 같은 시간
const STILL_SEC := 0.4
const TIP := ["물속 카메라예요", "물속 이웃을 놀라게 하지 않고 볼 수 있어요. 가만히 서서 창을 보면 도감에 적혀요."]
const WOOD := Color(0.42, 0.29, 0.19)
const BODY := Color(0.24, 0.3, 0.33)
const LENS := Color(0.09, 0.12, 0.14)
const LENS_LAYER := 1 << 19

static var told := false

var land: StreamLand
var world: Node3D
var cams: Array[Dictionary] = []
var open_i := -1  # 지금 열린 카메라(-1 이면 닫힘)
var obs := 0.0
var obs_sp := ""
var status := ""
var _look_t := {}

var _layer: CanvasLayer
var _root: Control
var _panel: PanelContainer
var _title: Label
var _state: Label
var _bar: ProgressBar
var _vp: SubViewport
var _cam: Camera3D
var _m := {}
var _t := 0.0
var _laid_btn := Rect2()


func setup(l: StreamLand, w: Node3D) -> void:
	land = l
	world = w
	cams = l.cams
	name = "StreamCam"


func _ready() -> void:
	var wt: Variant = world.get("wt") if world != null else null
	_merge = {} if wt is Dictionary and bool((wt as Dictionary).get("merge_static", false)) else null
	for c in cams:
		_build_post(c)
	_merged_out()
	_build_view()


## 폰(world_tier.gd 의 merge_static): 두 카메라의 조각을 재질이 같은 것끼리 그물 하나로 모음(16조각이 4개. 보이는 것과 그림자 그리기가 12번씩 줆).
## 빛깔은 꼭짓점 빛깔로 옮김(같은 sRGB 값이라 그림은 같음). null 이면 조각마다 따로(PC)
var _merge: Variant = null


## 모은 꼭짓점을 그룹마다 MeshInstance3D 하나로
func _merged_out() -> void:
	if _merge == null:
		return
	for k in _merge:
		var g: Dictionary = _merge[k]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g.v
		arr[Mesh.ARRAY_NORMAL] = g.n
		arr[Mesh.ARRAY_COLOR] = g.c
		arr[Mesh.ARRAY_INDEX] = g.i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "Cam_" + k
		mi.mesh = m
		var mat: StandardMaterial3D = g.mat
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.albedo_color = Color.WHITE
		mi.material_override = mat
		mi.layers = g.layers
		add_child(mi)


# ---------------------------------------------------------------- 모형

func _h(p: Vector2) -> float:
	return float(world.call("height_at", p.x, p.y)) if world != null and world.has_method("height_at") else 0.0


func _mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


## group: 폰에서 모을 무리(같은 재질끼리). mat 를 주면 그 재질(빛깔은 col)
func _mesh(parent: Node3D, mesh: Mesh, col: Color, at: Vector3, basis := Basis.IDENTITY, group := "base", mat: StandardMaterial3D = null, layers := 1) -> void:
	if mat == null:
		mat = _mat(col)
	else:
		mat.albedo_color = col
	if _merge != null:
		_lean(mesh)
		_merge_add(group, mesh, col, Transform3D(basis, at), mat, layers)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis, at)
	mi.layers = layers
	parent.add_child(mi)


## 폰: 몇 cm 짜리 둥근 조각의 쪼갬을 줄임(기본 공은 세모 4천 개. 지름 2.4cm 불빛 점과 7cm 렌즈에는 16쪽이면 테두리가 화소 하나 안에서 같음).
## 두 카메라의 세모가 보이는 것과 그림자에서 5만 2천에서 6천쯤으로 줆
func _lean(mesh: Mesh) -> void:
	if mesh is SphereMesh:
		(mesh as SphereMesh).radial_segments = 16
		(mesh as SphereMesh).rings = 8
	elif mesh is CapsuleMesh:
		(mesh as CapsuleMesh).radial_segments = 16
		(mesh as CapsuleMesh).rings = 2
	elif mesh is CylinderMesh:
		(mesh as CylinderMesh).radial_segments = mini((mesh as CylinderMesh).radial_segments, 16)
		(mesh as CylinderMesh).rings = 0


func _merge_add(group: String, mesh: Mesh, col: Color, t: Transform3D, mat: StandardMaterial3D, layers: int) -> void:
	if not _merge.has(group):
		_merge[group] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "mat": mat, "layers": layers}
	var g: Dictionary = _merge[group]
	var a := mesh.surface_get_arrays(0)
	var base: int = (g.v as PackedVector3Array).size()
	var nb := t.basis.inverse().transposed()
	for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
		g.v.append(t * v)
		g.c.append(col)
	for n: Vector3 in a[Mesh.ARRAY_NORMAL]:
		g.n.append((nb * n).normalized())
	for i: int in a[Mesh.ARRAY_INDEX]:
		g.i.append(base + i)


## 둑의 말뚝(위에 작은 화면 상자), 물속 렌즈까지 비스듬히 내린 대, 렌즈 통
func _build_post(c: Dictionary) -> void:
	var st: Vector2 = c.stand * U
	var wa: Vector2 = c.water * U
	var n: Vector2 = c.normal
	var post := Node3D.new()
	post.name = "Cam_" + String(c.cell)
	add_child(post)
	# 말뚝: 사람이 서는 자리 옆 둑 위(물 쪽이 아님)에 낮게. 위에 작은 카메라 몸통, 둥근 렌즈가 물을 봄
	var sd := Vector2(-n.y, n.x)
	var pp := st + sd * 0.4 + n * 0.08
	var g := _h(pp)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.038
	cyl.height = 0.42
	cyl.radial_segments = 10
	_mesh(post, cyl, WOOD, Vector3(pp.x, g + 0.21, pp.y))
	var face := Basis(Vector3.UP, atan2(-n.x, -n.y)) * Basis(Vector3.RIGHT, -0.35)  # 물 쪽을 보며 조금 숙임
	var top := Vector3(pp.x, g + 0.47, pp.y)
	var box := BoxMesh.new()
	box.size = Vector3(0.13, 0.1, 0.16)
	_mesh(post, box, BODY, top, face)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.042
	ring.bottom_radius = 0.042
	ring.height = 0.05
	ring.radial_segments = 16
	var lens_b := face * Basis(Vector3.RIGHT, PI * 0.5)
	_mesh(post, ring, Color(0.16, 0.18, 0.19), top + face * Vector3(0, 0, -0.1), lens_b)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.03
	glass.bottom_radius = 0.03
	glass.height = 0.01
	var gmat := _mat(Color.WHITE, 0.15)
	gmat.metallic = 0.4
	_mesh(post, glass, Color(0.2, 0.42, 0.5), top + face * Vector3(0, 0, -0.126), lens_b, "glass", gmat)
	var dot := SphereMesh.new()
	dot.radius = 0.012
	dot.height = 0.024
	var dmat := _mat(Color.WHITE)
	dmat.emission_enabled = true
	dmat.emission = Color(0.9, 0.2, 0.15)
	_mesh(post, dot, Color(0.9, 0.25, 0.2), top + face * Vector3(0.045, 0.035, -0.08), Basis.IDENTITY, "dot", dmat)
	# 대: 말뚝 아래에서 렌즈까지
	var wy := land.wl * U - 0.06
	var a := Vector3(pp.x, g + 0.05, pp.y)
	var b := Vector3(wa.x, wy, wa.y)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.018
	pole.bottom_radius = 0.018
	pole.height = a.distance_to(b)
	pole.radial_segments = 8
	var up := (a - b).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_mesh(post, pole, Color(0.55, 0.57, 0.55), (a + b) * 0.5, Basis(side, up, side.cross(up)).orthonormalized())
	# 렌즈 통: 물줄기를 따라 봄
	var lk: Vector2 = c.look
	var cap := CapsuleMesh.new()
	cap.radius = 0.05
	cap.height = 0.2
	var fwd := Vector3(lk.x, 0, lk.y).normalized()
	var r := Vector3.UP.cross(fwd).normalized()
	# 렌즈 통과 렌즈는 물속 창(LENS_LAYER 를 빼고 그림)에 비치지 않음
	_mesh(post, cap, BODY, b, Basis(r, fwd, r.cross(fwd)).orthonormalized(), "lens", null, LENS_LAYER)
	_mesh(post, SphereMesh.new(), LENS, b + fwd * 0.1, Basis.from_scale(Vector3.ONE * 0.07), "lens", null, LENS_LAYER)


# ---------------------------------------------------------------- 물속 창

func _build_view() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "UnderwaterView"
	_layer.layer = 6
	_layer.visible = false
	add_child(_layer)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_root)
	_vp = SubViewport.new()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	_cam = Camera3D.new()
	_cam.fov = 40.0  # 물고기 몸이 창 너비의 삼분의 일쯤(0.5~1m 거리)으로 들어오게 좁게
	_cam.cull_mask = 0xFFFFF & ~LENS_LAYER
	_cam.near = MIN_M
	_cam.far = 16.0
	_cam.environment = _env()
	_vp.add_child(_cam)
	_relayout()
	get_viewport().size_changed.connect(_relayout)


func _env() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.34, 0.33)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.78, 0.72)
	e.ambient_light_energy = 0.9
	e.fog_enabled = true
	e.fog_light_color = Color(0.22, 0.45, 0.42)
	e.fog_density = 0.9
	e.fog_sky_affect = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.1
	return e


## 화면 크기(PC, 폰)에 맞춰 창을 다시 지음. 오른쪽 아래, 걷는 화면의 아래 띠 위
func _relayout() -> void:
	if _root == null:
		return
	if _vp.get_parent() != null:
		_vp.get_parent().remove_child(_vp)
	for c in _root.get_children():
		_root.remove_child(c)
		c.queue_free()
	_m = UiLayout.metrics()
	_root.theme = NotebookTheme.build(_m)
	var vs := get_viewport().get_visible_rect().size
	var touch := UiLayout.touch()
	var w := clampf(vs.x * (0.36 if touch else 0.27), 320.0, 620.0)
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.theme_type_variation = "Card"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_panel)
	var box := UiKit.vbox(6.0)
	_panel.add_child(box)
	var head := UiKit.hbox(8.0)
	head.add_child(UiKit.icon("drop", float(_m.get("icon", 26))))
	_title = UiKit.label("물속 카메라", "")
	head.add_child(_title)
	box.add_child(head)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(w, w * 9.0 / 16.0)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.add_child(_vp)
	box.add_child(svc)
	# 물속 빛: 푸른 물빛을 옅게 덮고 가장자리를 어둡게(물낯이 얕아 렌즈가 물 밖 땅까지 보는 것을 누름)
	var tint := ColorRect.new()
	tint.color = Color(0.1, 0.36, 0.36, 0.28)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.add_child(tint)
	_state = UiKit.label("", "Small")
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state.custom_minimum_size.x = w
	box.add_child(_state)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(w, 6.0)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_bar)
	var pad := 16.0 if not touch else 12.0
	var bottom := float(_m.get("btn", 44.0)) * (1.9 if touch else 1.5)
	# 폰: 오른쪽 단추 줄의 왼쪽에 붙임(갯벌 카메라와 같음)
	var right := pad
	_laid_btn = _btn_rect()
	if _laid_btn.size.x > 0.0 and _laid_btn.position.x < vs.x - right:
		right = maxf(right, vs.x - _laid_btn.position.x + pad)
	# 오른쪽 아래에 제 크기만큼만(미리 정한 너비로 붙박음)
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var ms := _panel.get_combined_minimum_size()
	_panel.offset_right = -right
	_panel.offset_bottom = -bottom
	_panel.offset_left = -right - ms.x
	_panel.offset_top = -bottom - ms.y
	_vp.size = Vector2i(int(w), int(w * 9.0 / 16.0))
	if open_i >= 0:
		_title.text = "물속 카메라 · " + side_name(open_i)
	_show_state()


# ---------------------------------------------------------------- 장면마다

func _walk() -> Node:
	return get_tree().get_first_node_in_group("walk_mode") if is_inside_tree() else null


## 걷는 화면의 오른쪽 단추 줄 자리. 없거나 숨었으면 빈 칸
func _btn_rect() -> Rect2:
	var out := Rect2()
	var w := _walk()
	if w == null:
		return out
	var ui: Node = w.get_node_or_null("../../UI")
	var bar: Variant = ui.get("walkbar") if ui != null else null
	var hud: Variant = w.get("hud")
	for b in [bar.buttons if bar != null else null, hud.buttons if hud != null else null]:
		if b != null and is_instance_valid(b) and (b as Control).is_visible_in_tree() and (b as Control).size.x > 0.0:
			var r := (b as Control).get_global_rect()
			out = r if out.size.x <= 0.0 else out.merge(r)
	return out


## 사람이 선 카메라(-1 이면 없음)
func cam_at(pos_m: Vector2) -> int:
	for i in cams.size():
		var st: Vector2 = cams[i].stand * U
		if pos_m.distance_to(st) < 0.3 * U * 0.85:
			return i
	return -1


func _process(dt: float) -> void:
	_t += dt
	var w := _walk()
	var i := -1
	if w != null and Game.mode == Game.MODE_WALK and str(w.get("hide")) != "" and not bool(w.get("cam_on")):
		i = cam_at(w.get("pos"))
	if i != open_i:
		_open(i)
	if open_i < 0:
		return
	if _btn_rect() != _laid_btn:
		_relayout()
	_aim(open_i)
	step(dt, float(w.get("still_t")))


func _open(i: int) -> void:
	open_i = i
	_dir = Vector3.ZERO
	obs = 0.0
	obs_sp = ""
	_look_t = {}
	_layer.visible = i >= 0
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if i >= 0 else SubViewport.UPDATE_DISABLED
	if i < 0:
		return
	if world != null:
		_vp.world_3d = world.get_world_3d()
	if not told:
		told = true
		Bus.toast.emit(TIP[0], TIP[1], 0)
	_title.text = "물속 카메라 · " + side_name(i)
	_aim(i)
	_show_state()


## 렌즈 곁의 칸 이름("여울 곁", "깊은 물 곁" 따위). 칸은 바뀔 수 있어 열 때마다 읽음
func side_name(i: int) -> String:
	var k: String = cams[i].cell
	var tile := "bank"
	if Game.state != null and Game.state.z.has("stream"):
		tile = str(Game.state.z.stream.tiles.get(k, "bank"))
	var nm := "냇물"
	var z = Game.content.zone("stream") if Game.content != null else null
	if z is Dictionary:
		for t in z.get("tiles", []):
			if t.id == tile:
				nm = String(t.name)
	return nm + " 곁"


## 렌즈: 물낯 아래 물속에서 물줄기를 따라 봄. 아주 조금 흔들림
func _aim(i: int) -> void:
	var c: Dictionary = cams[i]
	var wa: Vector2 = c.water
	var b := land.brook.at(wa.x, wa.y)
	var surf := land.wl * U
	var bed := float(_bed_at(wa))
	# 렌즈는 바닥 가까이(물이 얕아 가운데에 두면 바닥이 렌즈 바로 아래라 창에 안 들어옴). 바닥이 앞으로 깔려 보임
	var y := minf(surf - 0.03, bed + 0.05)
	var lk: Vector2 = c.look
	var sway := 0.04 * sin(_t * 0.7)
	var at := Vector3(wa.x * U, y, wa.y * U)
	var dir := Vector3(lk.x, -0.1, lk.y).normalized().rotated(Vector3.UP, sway)
	# 알맞은 거리(MIN_M~FOLLOW_M)에 있는 가장 가까운 물고기 쪽으로 천천히 돌아봄. 바닥 자갈이 함께 보이게 조금 숙임
	var f := _follow(at, Vector3(lk.x, 0, lk.y).normalized())
	if f != Vector3.INF:
		var to := (f - at)
		to.y = minf(to.y, 0.0) - 0.1 * to.length()
		_dir = _dir.slerp(to.normalized(), 0.06) if _dir != Vector3.ZERO else to.normalized()
	elif _dir == Vector3.ZERO:
		_dir = dir
	else:
		_dir = _dir.slerp(dir, 0.02)
	_cam.transform = Transform3D(Basis.looking_at(_dir.normalized(), Vector3.UP), at)
	if b.is_empty():
		return


var _dir := Vector3.ZERO


## 렌즈 앞 반쪽(바라보는 쪽에서 70도 안)에서 MIN_M~FOLLOW_M 거리의 가장 가까운 물고기 자리. 없으면 INF
func _follow(at: Vector3, fwd: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3.INF
	var best := Vector3.INF
	var bd := FOLLOW_M
	for a in get_tree().get_nodes_in_group("actors"):
		if not (a is Node3D) or str(a.get("kind")) != "fish" or bool(a.get("gone")) or bool(a.get("intruder")):
			continue
		var p: Vector3 = (a as Node3D).global_position
		var v := p - at
		var d := v.length()
		var h := Vector3(v.x, 0, v.z).normalized()
		if d > MIN_M + 0.1 and d < bd and h.dot(fwd) > 0.34:
			bd = d
			best = p
	return best


func _bed_at(wa: Vector2) -> float:
	if world != null and world.has_method("height_at"):
		return float(world.call("height_at", wa.x * U, wa.y * U))
	return float(land.brook.at(wa.x, wa.y).bed) * U


## 창에 잡힌 물고기(가까운 차례). 렌즈에서 NEAR_M 안이고 렌즈의 시야 안
func fish_in_view() -> Array:
	var out := []
	if open_i < 0:
		return out
	var lens: Vector3 = _cam.transform.origin
	for a in get_tree().get_nodes_in_group("actors"):
		if not (a is Node3D) or str(a.get("kind")) != "fish" or bool(a.get("gone")) or bool(a.get("intruder")):
			continue
		var p: Vector3 = (a as Node3D).global_position
		var d := lens.distance_to(p)
		if d > MIN_M and d < NEAR_M and _cam.is_position_in_frustum(p):
			out.append([d, str(a.get("sp"))])
	out.sort_custom(func(x, y): return x[0] < y[0])
	return out.map(func(x): return x[1])


## 바라보기: 가만히 서서 창에 물고기가 있으면 차오르고, 다 차면 도감에 적음
func step(dt: float, still: float) -> void:
	var seen := fish_in_view()
	var sim = Game.sim
	var tgt := ""
	var any := ""
	if still > STILL_SEC:
		for sp in seen:
			if any == "":
				any = sp
			if sim != null and sim.can_record("stream", sp):
				tgt = sp
				break
	if tgt != "":
		if obs_sp != tgt:
			obs_sp = tgt
			obs = 0.0
		obs += dt / WATCH_SEC
		if obs >= 1.0:
			obs = 0.0
			obs_sp = ""
			sim.record(tgt)
			status = Text.josa(_name(tgt), "을/를") + " 도감에 적었어요"
	else:
		obs = maxf(0.0, obs - dt * 0.8)
		if obs == 0.0:
			obs_sp = ""
		if any != "" and sim != null and not Num.truthy(Game.state.get("today", {}).get("watched", {}).get(any)):
			_look_t[any] = float(_look_t.get(any, 0.0)) + dt
			if _look_t[any] > 3.0:
				_look_t[any] = 0.0
				if sim.watched(any):
					Bus.toast.emit("조용히 지켜봤어요", Text.josa(_name(any), "이/가") + " 조금 더 편안해해요.", 0)
	_seen = seen
	_show_state()


var _seen: Array = []


func _name(sp: String) -> String:
	return Game.content.sp[sp].name if Game.content != null and Game.content.sp.has(sp) else sp


func _show_state() -> void:
	if _state == null or not is_instance_valid(_state):
		return
	var names := []
	for sp in _seen:
		var nm := _name(String(sp))
		if not nm in names:
			names.append(nm)
	if obs_sp != "":
		_state.text = _name(obs_sp) + "를 비추는 중이에요. 가만히 있어요."
	elif not names.is_empty():
		_state.text = "지금 보여요: " + ", ".join(names)
	elif status != "":
		_state.text = status
	else:
		_state.text = "아직 물고기가 없어요. 조용히 기다려 봐요."
	_bar.value = obs
	_bar.visible = obs_sp != ""
