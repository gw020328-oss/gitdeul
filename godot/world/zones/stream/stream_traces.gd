class_name StreamTraces
extends Node3D
## 봄 냇가에서 물속 이웃이 남기는 흔적(규원 12월 10일: 들름, 머묾, 깃듦을 흔적으로 보임). 보이기만 하고 규칙은 건드리지 않음.
##
## - 들름(단계 1): 스쳐 가는 기척. 물낯의 파문이 번지고 그림자가 물줄기를 따라 지나감
## - 머묾(단계 2): 한 자리에 머무는 무리. 그림자 여럿이 한 자리를 느리게 돎
## - 깃듦(단계 3): 그 자리에 계속 남는 표식
##     어름치: 여울 바닥에 잔자갈을 쌓은 산란탑(도감 이야기: 4~5월 여울에 알을 낳고 잔자갈로 탑을 쌓음, 길이 35~48cm, 높이 5~12cm)
##     피라미: 수컷의 혼인색(도감 이야기: 수컷은 알 낳을 철에 빛깔이 뚜렷해짐). 와 있는 피라미에 빛깔을 덧입힘
##     그 밖의 종: 공통 꼴. 늘 머무는 자리에 남는 잔잔한 파문 둘레와 옅은 바닥 자리(종마다의 습성은 확인된 것만 넣음)
## 자리는 그 이웃이 와 있는 칸(Z.here[sp].cell)의 물줄기 곁. 종마다 조금씩 비켜 겹치지 않게 함

const U := 2.7
const REFRESH := 1.0
const NUPTIAL := Color(0.95, 0.42, 0.28, 0.42)  # 피라미 수컷의 붉은 혼인색
const OWN := {"eoreumchi": "tower", "pirami": "nuptial"}

var land: StreamLand
var world: Node3D
var marks := {}  # sp -> {stage, node}
var _t := 0.0
var _left := 0.0
var _ripple_mat: StandardMaterial3D
var _shadow_mat: StandardMaterial3D
var _pebble_mat: StandardMaterial3D
var _patch_mat: StandardMaterial3D
var _nuptial_mat: StandardMaterial3D


func setup(l: StreamLand, w: Node3D) -> void:
	land = l
	world = w
	name = "StreamTraces"
	_ripple_mat = _flat(Color(0.92, 0.97, 1.0, 0.5))
	_shadow_mat = _flat(Color(0.08, 0.11, 0.1, 0.42))
	_patch_mat = _flat(Color(0.78, 0.74, 0.62, 0.55))
	_pebble_mat = StandardMaterial3D.new()
	_pebble_mat.albedo_color = Color(0.66, 0.6, 0.5)
	_pebble_mat.roughness = 0.9
	_nuptial_mat = _flat(NUPTIAL)
	_nuptial_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_nuptial_mat.roughness = 0.5


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	return m


func _ready() -> void:
	refresh()


func _process(dt: float) -> void:
	_t += dt
	_left -= dt
	if _left <= 0.0:
		_left = REFRESH
		refresh()
	_animate()


## 지금 와 있는 물고기와 단계를 읽어 흔적을 맞춤
func refresh() -> void:
	var want := wanted()
	for sp in marks.keys():
		if not want.has(sp) or int(want[sp].stage) != int(marks[sp].stage):
			if is_instance_valid(marks[sp].node):
				marks[sp].node.queue_free()
			marks.erase(sp)
	for sp in want:
		if not marks.has(sp):
			var n := _build(String(sp), int(want[sp].stage), want[sp].at)
			add_child(n)
			marks[sp] = {"stage": int(want[sp].stage), "node": n}
	_tint_pirami(want.has("pirami") and int(want.pirami.stage) == 3)


## 보일 흔적: sp -> {stage, at(땅 단위 자리)}. 들름과 머묾은 지금 보이는 이웃만, 깃듦은 와 있으면 늘
func wanted() -> Dictionary:
	var out := {}
	if Game.state == null or Game.sim == null or Game.content == null or not Game.state.z.has("stream"):
		return out
	var Z: Dictionary = Game.state.z.stream
	for sp_id in Z.get("here", {}):
		var sp = Game.content.sp.get(sp_id)
		if sp == null or str(sp.get("kind")) != "fish":
			continue
		var st: int = Game.sim.stage(sp_id)
		if st <= 0:
			continue
		if st < 3 and not Game.sim.visible("stream", sp_id):
			continue
		var h = Z.here[sp_id]
		out[sp_id] = {"stage": mini(st, 3), "at": spot(String(sp_id), str(h.get("cell", "0,0")))}
	return out


## 그 칸 안 물줄기 곁의 자리(땅 단위). 종마다 이름으로 정한 만큼 비킴
func spot(sp_id: String, cell: String) -> Vector2:
	var c := WorldHex.center_k(cell)
	var hsh := float(hash(sp_id) % 1000) / 1000.0
	var x := c.x + (hsh - 0.5) * 0.5
	var b := land.brook.at(x, land.brook.z_at(x))
	var side := (hsh * 7.0 - floorf(hsh * 7.0)) - 0.5
	return Vector2(x, land.brook.z_at(x) + side * float(b.hw) * 0.9)


func _surf() -> float:
	return land.wl * U + 0.012


func _bed(p: Vector2) -> float:
	if world != null and world.has_method("height_at"):
		return float(world.call("height_at", p.x * U, p.y * U))
	return float(land.brook.at(p.x, p.y).bed) * U


func _build(sp_id: String, st: int, at: Vector2) -> Node3D:
	var n := Node3D.new()
	n.name = "Trace_%s_%d" % [sp_id, st]
	n.position = Vector3(at.x * U, 0.0, at.y * U)
	var b := land.brook.at(at.x, at.y)
	n.set_meta("flow", Vector2(float(b.fx), float(b.fz)))
	n.set_meta("sp", sp_id)
	if st == 1:
		_ripples(n, 2)
		_shadow(n, "Pass", 0.0, 0.26)
	elif st == 2:
		for i in 5:
			_shadow(n, "School%d" % i, float(i) / 5.0, 0.16)
		_ripples(n, 1)
	else:
		var own: String = OWN.get(sp_id, "")
		if own == "tower":
			_tower(n, at)
		elif own == "nuptial":
			for i in 4:
				_shadow(n, "School%d" % i, float(i) / 4.0, 0.16)
		else:
			_patch(n, at)
			_ripples(n, 1)
		n.set_meta("kind", own if own != "" else "common")
	return n


func _ripples(n: Node3D, k: int) -> void:
	for i in k:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.92
		tm.outer_radius = 1.0
		tm.rings = 24
		tm.ring_segments = 4
		var mi := MeshInstance3D.new()
		mi.name = "Ripple%d" % i
		mi.mesh = tm
		mi.material_override = _ripple_mat.duplicate()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = _surf()
		mi.set_meta("phase", float(i) / float(k))
		n.add_child(mi)


## 물속 그림자 하나(납작한 타원). phase 는 도는 자리의 처음 각, len 은 몸 길이(m)
func _shadow(n: Node3D, nm: String, phase: float, ln: float) -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 12
	sm.rings = 6
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = sm
	mi.material_override = _shadow_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(ln * 0.36, 0.02, ln)
	mi.position.y = _surf() - 0.05
	mi.set_meta("phase", phase)
	n.add_child(mi)


## 어름치 산란탑: 잔자갈을 낮은 무덤처럼 쌓음(길이 약 0.42m, 높이 약 0.1m). 물 흐르는 쪽으로 길쭉함
func _tower(n: Node3D, at: Vector2) -> void:
	var t := Node3D.new()
	t.name = "Tower"
	var bed := _bed(at)
	t.position.y = bed
	var fl: Vector2 = n.get_meta("flow")
	t.rotation.y = atan2(fl.x, fl.y)
	n.add_child(t)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7351
	var mm := SphereMesh.new()
	mm.radius = 0.5
	mm.height = 1.0
	mm.radial_segments = 8
	mm.rings = 4
	for i in 34:
		var u := rng.randf()
		var r := sqrt(u)
		var a := rng.randf() * TAU
		var px := cos(a) * r * 0.13
		var pz := sin(a) * r * 0.21
		var py := (1.0 - r) * 0.085 + rng.randf() * 0.012
		var s := rng.randf_range(0.035, 0.06)
		var mi := MeshInstance3D.new()
		mi.mesh = mm
		var m := _pebble_mat.duplicate() as StandardMaterial3D
		m.albedo_color = _pebble_mat.albedo_color.lightened(rng.randf_range(-0.12, 0.16))
		mi.material_override = m
		mi.position = Vector3(px, py, pz)
		mi.scale = Vector3(s, s * 0.7, s * 1.1)
		t.add_child(mi)


## 공통의 남는 표식: 늘 머무는 자리의 옅은 바닥 자리
func _patch(n: Node3D, at: Vector2) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.2
	cm.height = 0.004
	cm.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.name = "Patch"
	mi.mesh = cm
	mi.material_override = _patch_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = _bed(at) + 0.01
	n.add_child(mi)


## 파문은 번지며 옅어지고, 그림자는 지나가거나(들름) 한 자리를 돎(머묾, 피라미 깃듦)
func _animate() -> void:
	for sp in marks:
		var n: Node3D = marks[sp].node
		if not is_instance_valid(n):
			continue
		var fl: Vector2 = n.get_meta("flow")
		for c in n.get_children():
			if not c.has_meta("phase"):
				continue
			var ph: float = c.get_meta("phase")
			if c.name.begins_with("Ripple"):
				var k := fposmod(_t / 2.6 + ph, 1.0)
				var r := lerpf(0.05, 0.45, k)
				c.scale = Vector3(r, 0.02, r)
				(c.material_override as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - k)
			elif c.name == "Pass":
				var k := fposmod(_t / 3.2, 1.0)
				var d := lerpf(-0.9, 0.9, k)
				c.position.x = fl.x * d
				c.position.z = fl.y * d
				c.rotation.y = atan2(fl.x, fl.y)
				c.visible = k > 0.05 and k < 0.95
			elif c.name.begins_with("School"):
				var a := _t * 0.35 + ph * TAU
				var rr := 0.3 + 0.06 * sin(_t * 0.9 + ph * 5.0)
				c.position.x = cos(a) * rr
				c.position.z = sin(a) * rr * 0.6
				c.rotation.y = -a


## 피라미가 깃들면 와 있는 피라미에 혼인색을 덧입힘(덧입힌 것만 걷어 냄)
func _tint_pirami(on: bool) -> void:
	if not is_inside_tree():
		return
	for a in get_tree().get_nodes_in_group("actors"):
		if str(a.get("sp")) != "pirami":
			continue
		for mi in a.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			if on and g.material_overlay == null:
				g.material_overlay = _nuptial_mat
				g.set_meta("nuptial", true)
			elif not on and g.has_meta("nuptial"):
				g.material_overlay = null
				g.remove_meta("nuptial")
