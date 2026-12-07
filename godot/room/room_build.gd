class_name RoomBuild
extends RefCounted
## 방을 짓는 곳(G13). 웹 판 room.js 의 방(화목난로, 흔들의자, 깔개, 창, 침대, 등불, 무명실)을 둥근 상자 그물로 다시 지음.
## 블렌더 물건이 서기 전까지는 이 모양으로 자리와 느낌을 잡음. 무늬 그림 없이 꼭짓점 빛깔만 씀(그림 방향).
## 좌표는 웹 판과 같음: 방 가운데가 원점, x 오른쪽, y 위, z 카메라 쪽. 문은 앞(+z)벽인데 앞벽은 짓지 않음(잘라 낸 단면).
## 짓고 나면 노드 이름으로 부품을 찾을 수 있게 refs 사전에 담아 돌려줌.

const PLASTER := Color(0.90, 0.855, 0.77)
const WAINS := Color(0.55, 0.37, 0.23)
const BASEBOARD := Color(0.36, 0.23, 0.14)
const FLOOR := Color(0.58, 0.43, 0.30)
const CEIL := Color(0.74, 0.58, 0.41)
const POST := Color(0.36, 0.23, 0.15)
const BEAM := Color(0.42, 0.27, 0.17)
const IRON := Color(0.18, 0.17, 0.19)
const BRICK := Color(0.47, 0.30, 0.23)
const BED_WOOD := Color(0.60, 0.40, 0.25)
const CHAIR_WOOD := Color(0.45, 0.28, 0.17)
const CUSHION := Color(0.64, 0.22, 0.17)
const QUILT := Color(0.32, 0.40, 0.52)
const LINEN := Color(0.93, 0.90, 0.82)
const PAPER := Color(0.96, 0.93, 0.86)
const CURTAIN := Color(0.95, 0.90, 0.82)
const BRASS := Color(0.85, 0.64, 0.34)
const LOG := Color(0.52, 0.34, 0.22)
const LOG_END := Color(0.9, 0.70, 0.46)
const SNOW := Color(0.88, 0.90, 0.95)
const RUG_COLS := [Color(0.56, 0.36, 0.28), Color(0.84, 0.79, 0.68), Color(0.52, 0.55, 0.56), Color(0.70, 0.60, 0.44), Color(0.48, 0.32, 0.26), Color(0.80, 0.76, 0.66), Color(0.50, 0.50, 0.42), Color(0.66, 0.56, 0.48)]

## 물건 자리(웹 판 room.js 와 같음)
const STOVE_AT := Vector3(-1.08, 0.0, -0.85)
const STOVE_RY := 0.72
const CHAIR_AT := Vector3(-0.3, 0.0, -0.36)
const CHAIR_RY := -2.05
const BED_X0 := 0.62
const BED_X1 := 1.56
const BED_Z0 := -1.33
const BED_Z1 := 0.59
const RUG_AT := Vector3(-0.2, 0.0, 0.05)

var refs := {}
var _root: Node3D
var _mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


## 방을 root 아래에 지음. 돌려주는 사전: chair, stove, bed(노드), picks(id -> AABB), fire_pos, lamp_pos, flames, ember, lamp_glass, strings, decor 등
func build(root: Node3D) -> Dictionary:
	_root = root
	_mat = RoomKit.mat()
	_rng.seed = 13
	refs = {"picks": {}}
	_shell()
	_window()
	_stove()
	_chair()
	_rug()
	_bed()
	_table_lamp()
	_wood_pile()
	_line()
	_outside()
	return refs


func _node(parent: Node, n: String, pos: Vector3 = Vector3.ZERO, ry: float = 0.0) -> Node3D:
	var nd := Node3D.new()
	nd.name = n
	nd.position = pos
	nd.rotation.y = ry
	parent.add_child(nd)
	return nd


func _vary(c: Color, amount: float) -> Color:
	var f := 1.0 + (_rng.randf() - 0.5) * amount
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f * (1.0 + (_rng.randf() - 0.5) * 0.04), 0, 1), clampf(c.b * f, 0, 1))


# ---------------------------------------------------------------- 방의 겉(벽, 마루, 천장, 기둥)

func _shell() -> void:
	var W := RoomCfg.room_w()
	var D := RoomCfg.room_d()
	var EH := RoomCfg.eave()
	var RH := RoomCfg.ridge()
	var X0 := RoomCfg.x0()
	var X1 := RoomCfg.x1()
	var Z0 := RoomCfg.z0()
	var Z1 := RoomCfg.z1()
	var WT := RoomCfg.WT
	var wh := 0.86  # 징두리 널판의 높이
	var k := RoomKit.new()
	# 마루: 길이로 깐 널. 판마다 빛깔이 조금 다름
	var bw := 0.135
	var x := X0
	while x < X1 - 0.001:
		var w := minf(bw, X1 - x)
		k.slab(Vector3(w - 0.006, 0.06, D), _vary(FLOOR, 0.22), RoomKit.xf(x + w * 0.5, -0.03, 0.0))
		x += bw
	k.slab(Vector3(W + 2.0 * WT, 0.04, D + WT), Color(0.2, 0.13, 0.08), RoomKit.xf(0, -0.07, -WT * 0.5))
	# 뒷벽(창 구멍): 위는 회벽, 아래는 널판
	var wx0: float = RoomCfg.WIN.x - float(RoomCfg.WIN.w) * 0.5
	var wx1: float = RoomCfg.WIN.x + float(RoomCfg.WIN.w) * 0.5
	var wy0: float = RoomCfg.WIN.y0
	var wy1: float = RoomCfg.WIN.y1
	var zb := Z0 - WT * 0.5
	k.slab(Vector3(wx0 - (X0 - WT), EH, WT), PLASTER, RoomKit.xf((X0 - WT + wx0) * 0.5, EH * 0.5, zb), 0.06)
	k.slab(Vector3((X1 + WT) - wx1, EH, WT), PLASTER, RoomKit.xf((wx1 + X1 + WT) * 0.5, EH * 0.5, zb), 0.06)
	k.slab(Vector3(wx1 - wx0, EH - wy1, WT), PLASTER, RoomKit.xf((wx0 + wx1) * 0.5, (wy1 + EH) * 0.5, zb), 0.06)
	k.slab(Vector3(wx1 - wx0, wy0, WT), PLASTER, RoomKit.xf((wx0 + wx1) * 0.5, wy0 * 0.5, zb), 0.06)
	# 옆벽: 처마 높이까지의 판과 박공
	for sd: float in [-1.0, 1.0]:
		var xs: float = (X0 - WT * 0.5) if sd < 0 else (X1 + WT * 0.5)
		k.slab(Vector3(WT, EH, D), PLASTER, RoomKit.xf(xs, EH * 0.5, 0.0), 0.06)
		k.prism(Vector2(Z0, EH), Vector2(Z1, EH), Vector2(0, RH), WT, PLASTER, Transform3D(Basis.from_euler(Vector3(0, -PI * 0.5, 0)), Vector3(xs, 0, 0)))
	# 징두리 널판(벽 안쪽에 조금 붙임)과 띠장, 걸레받이
	var pw := 0.115
	var xx := X0
	while xx < X1 - 0.001:
		var w2 := minf(pw, X1 - xx)
		k.slab(Vector3(w2 - 0.004, wh, 0.025), _vary(WAINS, 0.2), RoomKit.xf(xx + w2 * 0.5, wh * 0.5, Z0 + 0.0125), 0.08)
		xx += pw
	var zz := Z0
	while zz < Z1 - 0.001:
		var w3 := minf(pw, Z1 - zz)
		for sd: float in [-1.0, 1.0]:
			var xs2: float = (X0 + 0.0125) if sd < 0 else (X1 - 0.0125)
			k.slab(Vector3(0.025, wh, w3 - 0.004), _vary(WAINS, 0.2), RoomKit.xf(xs2, wh * 0.5, zz + w3 * 0.5), 0.08)
		zz += pw
	k.box(Vector3(W, 0.05, 0.05), Color(0.4, 0.26, 0.16), RoomKit.xf(0, wh, Z0 + 0.025), 0.02)
	for sd: float in [-1.0, 1.0]:
		var xs3: float = (X0 + 0.025) if sd < 0 else (X1 - 0.025)
		k.box(Vector3(0.05, 0.05, D), Color(0.4, 0.26, 0.16), RoomKit.xf(xs3, wh, 0.0), 0.02)
	k.box(Vector3(W, 0.09, 0.03), BASEBOARD, RoomKit.xf(0, 0.045, Z0 + 0.03), 0.012)
	for sd: float in [-1.0, 1.0]:
		var xs4: float = (X0 + 0.03) if sd < 0 else (X1 - 0.03)
		k.box(Vector3(0.03, 0.09, D), BASEBOARD, RoomKit.xf(xs4, 0.045, 0.0), 0.012)
	# 지붕 안쪽: 서까래 사이의 소나무 널. 뒤 비탈과 앞 비탈
	var slope := atan2(RH - EH, D * 0.5)
	var slen := sqrt((D * 0.5) * (D * 0.5) + (RH - EH) * (RH - EH)) + 0.22
	var strips := 12
	for sd: float in [-1.0, 1.0]:
		for i in strips:
			var f := (float(i) + 0.5) / float(strips)
			var l0 := slen / float(strips)
			# 비탈을 따라 처마 쪽(f=0) 에서 용마루 쪽(f=1)으로
			var zc: float = sd * (D * 0.5 + 0.1 - f * (D * 0.5 + 0.1))
			var yc := EH - 0.05 + f * (RH - EH + 0.05)
			var t := Transform3D(Basis.from_euler(Vector3(slope * sd, 0, 0)), Vector3(0, yc, zc))
			k.slab(Vector3(W + 0.4, 0.05, l0 - 0.008), _vary(CEIL, 0.16), t)
	# 기둥과 보(짙은 밤빛): 네 모서리 기둥, 양쪽 도리, 옆의 보, 가운데 대들보
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(0.16, EH, 0.16), POST, RoomKit.xf(sx * (W * 0.5 - 0.08), EH * 0.5, sz * (D * 0.5 - 0.08)), 0.05, 0.08)
	for sz: float in [-1.0, 1.0]:
		k.box(Vector3(W + 0.1, 0.16, 0.17), BEAM, RoomKit.xf(0, EH - 0.08, sz * (D * 0.5 - 0.08)), 0.05)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(0.17, 0.16, D), BEAM, RoomKit.xf(sx * (W * 0.5 - 0.08), EH - 0.08, 0), 0.05)
	k.box(Vector3(W, 0.14, 0.14), BEAM, RoomKit.xf(0, RH - 0.08, 0), 0.05)
	var mi := k.instance(_root, "Shell", _mat)
	refs["shell"] = mi


# ---------------------------------------------------------------- 창과 커튼, 창밖

func _window() -> void:
	var Z0 := RoomCfg.z0()
	var wx: float = RoomCfg.WIN.x
	var ww: float = RoomCfg.WIN.w
	var wy0: float = RoomCfg.WIN.y0
	var wy1: float = RoomCfg.WIN.y1
	var k := RoomKit.new()
	var fr := 0.055
	var zf := Z0 + 0.05
	k.box(Vector3(ww + 0.12, fr, 0.09), Color(0.62, 0.42, 0.27), RoomKit.xf(wx, wy1 + fr * 0.4, zf), 0.02)
	k.box(Vector3(fr, wy1 - wy0, 0.09), Color(0.62, 0.42, 0.27), RoomKit.xf(wx - ww * 0.5 - fr * 0.3, (wy0 + wy1) * 0.5, zf), 0.02)
	k.box(Vector3(fr, wy1 - wy0, 0.09), Color(0.62, 0.42, 0.27), RoomKit.xf(wx + ww * 0.5 + fr * 0.3, (wy0 + wy1) * 0.5, zf), 0.02)
	k.box(Vector3(0.03, wy1 - wy0, 0.04), Color(0.7, 0.5, 0.33), RoomKit.xf(wx, (wy0 + wy1) * 0.5, Z0 - 0.04), 0.01)
	k.box(Vector3(ww, 0.03, 0.04), Color(0.7, 0.5, 0.33), RoomKit.xf(wx, (wy0 + wy1) * 0.5, Z0 - 0.04), 0.01)
	k.box(Vector3(ww + 0.22, 0.045, 0.2), Color(0.66, 0.45, 0.29), RoomKit.xf(wx, wy0 - 0.012, Z0 + 0.09), 0.02)
	# 커튼: 창 양옆으로 늘어진 두툼한 천과 막대
	k.cyl(0.014, ww + 0.62, CURTAIN.darkened(0.45), RoomKit.xf(wx, wy1 + 0.17, Z0 + 0.09, 0, 0, PI * 0.5), 8, 0.0)
	for sd: float in [-1.0, 1.0]:
		var cx := wx + sd * (ww * 0.5 + 0.16)
		k.box(Vector3(0.18, 1.2, 0.07), CURTAIN, RoomKit.xf(cx, wy1 + 0.1 - 0.6, Z0 + 0.1), 0.03, 0.1)
		k.box(Vector3(0.1, 0.5, 0.06), CURTAIN.darkened(0.06), RoomKit.xf(cx - sd * 0.04, 0.52, Z0 + 0.1), 0.025, 0.06)
	# 창턱의 화분과 잔
	k.cyl(0.04, 0.07, Color(0.72, 0.38, 0.26), RoomKit.xf(wx - 0.28, wy0 + 0.05, Z0 + 0.1), 10, 0.08, 0.05)
	for i in 3:
		k.ball(Vector3(0.025, 0.05, 0.02), Color(0.36, 0.55, 0.34), RoomKit.xf(wx - 0.28 + (i - 1) * 0.028, wy0 + 0.13, Z0 + 0.1, 0, 0, (i - 1) * 0.45), 4, 6, 0.1)
	k.cyl(0.026, 0.05, Color(0.93, 0.93, 0.9), RoomKit.xf(wx + 0.33, wy0 + 0.038, Z0 + 0.12), 10, 0.05)
	refs["window"] = k.instance(_root, "Window", _mat)


## 창밖: 눈 덮인 들, 먼 산, 잎 진 나무와 전봇대. 뒷벽 뒤에만 둠(앞쪽 단면에서는 보이지 않게)
func _outside() -> void:
	var out := _node(_root, "Outside")
	refs["outside"] = out
	var land := MeshInstance3D.new()
	land.name = "Snow"
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 220)
	land.mesh = pm
	var sm := RoomKit.flat(Color(0.86, 0.88, 0.93))
	land.material_override = sm
	land.position = Vector3(0, -0.16, -112)
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.add_child(land)
	refs["snow_mat"] = sm
	var hills := RoomKit.new()
	hills.ball(Vector3(120, 20, 24), Color(0.66, 0.70, 0.80), RoomKit.xf(-40, -4, -120), 10, 16, 0.2)
	hills.ball(Vector3(90, 13, 18), Color(0.58, 0.62, 0.70), RoomKit.xf(70, -3, -108), 8, 14, 0.2)
	hills.ball(Vector3(150, 8, 20), Color(0.78, 0.80, 0.86), RoomKit.xf(10, -3, -100), 8, 16, 0.2)
	var hm := RoomKit.mat()
	refs["hill_mat"] = hm
	hills.instance(out, "Hills", hm, false)
	# 나무, 전봇대(들녘의 물건을 그대로 씀)
	var props := [["bare_tree", Vector3(-3.4, -0.1, -8.0), 1.4, 0.4], ["bare_tree", Vector3(5.2, -0.1, -10.5), 1.2, 2.1], ["power_pole", Vector3(2.6, -0.1, -14.0), 1.0, 0.2], ["snow_pine", Vector3(-9.0, -0.1, -22.0), 1.6, 0.0], ["snow_pine", Vector3(8.0, -0.1, -26.0), 1.8, 1.0]]
	for p in props:
		var ps := load("res://assets/props/field/%s.glb" % p[0]) as PackedScene
		if ps == null:
			continue
		var inst := ps.instantiate() as Node3D
		inst.name = String(p[0]).to_pascal_case()
		inst.position = p[1]
		inst.scale = Vector3.ONE * float(p[2])
		inst.rotation.y = float(p[3])
		_no_shadow(inst)
		out.add_child(inst)
	# 별(밤): 아주 작은 공을 하늘 반구에 흩뿌림
	var st := RoomKit.new()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 70:
		var az := r.randf_range(-1.1, 1.1)
		var el := r.randf_range(0.08, 0.75)
		var d := 150.0
		var pos := Vector3(sin(az) * cos(el) * d, sin(el) * d, -cos(az) * cos(el) * d)
		var s := r.randf_range(0.25, 0.55)
		st.ball(Vector3(s, s, s), Color(1, 0.98, 0.92), RoomKit.xf(pos.x, pos.y, pos.z), 2, 4, 0.0)
	st.ball(Vector3(2.4, 2.4, 2.4), Color(1, 0.98, 0.9), RoomKit.xf(60, 85, -130), 5, 10, 0.0)
	var star_mat := RoomKit.flat(Color(1, 0.98, 0.92, 0.0), 1.0)
	star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	star_mat.vertex_color_use_as_albedo = false
	refs["star_mat"] = star_mat
	st.instance(out, "Stars", star_mat, false)


func _no_shadow(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		_no_shadow(c)


# ---------------------------------------------------------------- 화목난로

func _stove() -> void:
	var st := _node(_root, "Stove", STOVE_AT, STOVE_RY)
	refs["stove"] = st
	var k := RoomKit.new()
	# 벽돌: 뒷벽 구석 판과 왼쪽 벽 판. 벽돌마다 빛깔이 다름. 난로 뒤가 따뜻하게 보임
	var Z0 := RoomCfg.z0()
	var X0 := RoomCfg.x0()
	var rows := 22
	var bh := 0.078
	var bwid := 0.2
	for rr in rows:
		var off := 0.0 if rr % 2 == 0 else bwid * 0.5
		var xx := X0 + 0.025 - off
		while xx < -0.66:
			var x0c := maxf(xx, X0 + 0.02)
			var x1c := minf(xx + bwid, -0.66)
			if x1c - x0c > 0.03:
				var cc := _vary(BRICK, 0.34)
				k.box(Vector3(x1c - x0c - 0.012, bh - 0.012, 0.05), cc, RoomKit.xf((x0c + x1c) * 0.5, 0.03 + bh * (rr + 0.5), Z0 + 0.045), 0.012, 0.1)
			xx += bwid
	for rr in 14:
		var off2 := 0.0 if rr % 2 == 0 else bwid * 0.5
		var zz := Z0 + 0.02 - off2
		while zz < Z0 + 1.15:
			var z0c := maxf(zz, Z0 + 0.02)
			var z1c := minf(zz + bwid, Z0 + 1.15)
			if z1c - z0c > 0.03:
				k.box(Vector3(0.05, bh - 0.012, z1c - z0c - 0.012), _vary(BRICK, 0.34), RoomKit.xf(X0 + 0.05, 0.03 + bh * (rr + 0.5), (z0c + z1c) * 0.5), 0.012, 0.1)
			zz += bwid
	refs["bricks"] = k.instance(_root, "Bricks", _mat)
	var s := RoomKit.new()
	# 받침 돌판, 난로 몸, 다리, 문, 연통, 주전자
	s.box(Vector3(1.0, 0.04, 0.96), Color(0.30, 0.28, 0.30), RoomKit.xf(0, 0.02, 0.06), 0.015, 0.05)
	for sx: float in [-0.24, 0.24]:
		for sz: float in [-0.2, 0.2]:
			s.box(Vector3(0.06, 0.16, 0.06), IRON, RoomKit.xf(sx, 0.12, sz), 0.02)
	s.box(Vector3(0.62, 0.52, 0.5), IRON, RoomKit.xf(0, 0.46, 0.0), 0.05, 0.1)
	s.box(Vector3(0.66, 0.05, 0.54), Color(0.22, 0.21, 0.23), RoomKit.xf(0, 0.74, 0.0), 0.02)
	s.box(Vector3(0.38, 0.32, 0.03), Color(0.13, 0.12, 0.14), RoomKit.xf(0, 0.46, 0.255), 0.02)  # 문틀
	s.box(Vector3(0.02, 0.08, 0.03), BRASS, RoomKit.xf(0.2, 0.46, 0.272), 0.01)
	var chim_h := 2.45 - 0.77
	s.cyl(0.062, chim_h, Color(0.14, 0.13, 0.15), RoomKit.xf(0, 0.76 + chim_h * 0.5, -0.12), 12, 0.15)
	# 주전자: 몸 덩이, 뚜껑 꼭지, 주둥이
	s.ball(Vector3(0.11, 0.09, 0.11), Color(0.2, 0.36, 0.3), RoomKit.xf(-0.1, 0.84, 0.0), 6, 10, 0.2)
	s.ball(Vector3(0.025, 0.02, 0.025), Color(0.12, 0.2, 0.17), RoomKit.xf(-0.1, 0.94, 0.0), 3, 6, 0.0)
	s.cyl(0.018, 0.1, Color(0.2, 0.36, 0.3), RoomKit.xf(-0.01, 0.87, 0.0, 0, 0, -0.9), 8, 0.1, 0.012)
	s.instance(st, "Body", _mat)
	# 불: 문 안의 잉걸과 불꽃(그물이 아니라 불빛 재질)
	var ember := RoomKit.flat(Color(1.0, 0.42, 0.12), 2.0)
	var glow := MeshInstance3D.new()
	glow.name = "Glow"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.24, 0.01)
	glow.mesh = bm
	glow.material_override = ember
	glow.position = Vector3(0, 0.46, 0.272)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	st.add_child(glow)
	refs["ember"] = ember
	var flames := []
	var fmat := RoomKit.flat(Color(1.0, 0.78, 0.30), 2.6)
	for i in 3:
		var f := MeshInstance3D.new()
		f.name = "Flame%d" % i
		var sph := SphereMesh.new()
		sph.radius = 0.5
		sph.height = 1.0
		sph.radial_segments = 8
		sph.rings = 4
		f.mesh = sph
		f.material_override = fmat
		f.position = Vector3((i - 1) * 0.07, 0.41 + (0.03 if i == 1 else 0.0), 0.283)
		f.scale = Vector3(0.07, 0.15 if i == 1 else 0.11, 0.012)
		f.set_meta("sy", f.scale.y)
		f.set_meta("sx", f.scale.x)
		f.set_meta("px", f.position.x)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.add_child(f)
		flames.append(f)
	refs["flames"] = flames
	# 불빛이 놓일 자리(난로 앞 문 쪽)
	refs["fire_at"] = STOVE_AT + Basis(Vector3.UP, STOVE_RY) * Vector3(0, 0.48, 0.55)
	(refs["picks"] as Dictionary)["stove"] = AABB(STOVE_AT + Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 0.95, 0.8))


# ---------------------------------------------------------------- 흔들의자

func _chair() -> void:
	var ch := _node(_root, "Chair", CHAIR_AT, CHAIR_RY)
	refs["chair"] = ch
	var k := RoomKit.new()
	var w := CHAIR_WOOD
	# 앉는 널, 방석, 뒷다리와 앞다리, 팔걸이, 등받이 기둥과 살
	k.box(Vector3(0.5, 0.05, 0.46), w, RoomKit.xf(0, 0.42, 0.0), 0.02)
	k.box(Vector3(0.46, 0.07, 0.42), CUSHION, RoomKit.xf(0, 0.48, 0.01), 0.032, 0.14)
	for sx: float in [-0.21, 0.21]:
		k.box(Vector3(0.045, 0.4, 0.045), w, RoomKit.xf(sx, 0.2, 0.19), 0.018)
		k.box(Vector3(0.045, 0.4, 0.045), w, RoomKit.xf(sx, 0.2, -0.2), 0.018)
		k.box(Vector3(0.045, 0.3, 0.045), w, RoomKit.xf(sx, 0.58, 0.19), 0.018)
		k.box(Vector3(0.05, 0.036, 0.46), w, RoomKit.xf(sx, 0.66, 0.0), 0.016)
		k.box(Vector3(0.045, 0.62, 0.045), w, RoomKit.xf(sx, 0.72, -0.2, -0.12, 0, 0), 0.018)
	for i in 5:
		k.box(Vector3(0.03, 0.4, 0.025), w.lightened(0.05), RoomKit.xf(-0.16 + i * 0.08, 0.78, -0.235, -0.12, 0, 0), 0.01)
	k.box(Vector3(0.5, 0.07, 0.03), w, RoomKit.xf(0, 1.04, -0.255, -0.12, 0, 0), 0.015)
	# 흔들 받침: 둘레가 둥근 활을 짧은 조각으로
	var R := 1.3
	var segs := 9
	for sx: float in [-0.24, 0.24]:
		for i in segs:
			var z0s := -0.42 + 0.84 * float(i) / float(segs)
			var z1s := -0.42 + 0.84 * float(i + 1) / float(segs)
			var y0s := 0.045 + R - sqrt(R * R - z0s * z0s) - 0.0
			var y1s := 0.045 + R - sqrt(R * R - z1s * z1s)
			var mid := Vector3(sx, (y0s + y1s) * 0.5, (z0s + z1s) * 0.5)
			var ang := atan2(y1s - y0s, z1s - z0s)
			var ln := Vector2(z1s - z0s, y1s - y0s).length() + 0.012
			k.box(Vector3(0.04, 0.04, ln), w.darkened(0.12), RoomKit.xf(mid.x, mid.y, mid.z, -ang, 0, 0), 0.016)
		k.box(Vector3(0.036, 0.05, 0.036), w, RoomKit.xf(sx, 0.07, 0.19), 0.014)
		k.box(Vector3(0.036, 0.05, 0.036), w, RoomKit.xf(sx, 0.07, -0.2), 0.014)
	k.instance(ch, "Body", _mat)
	(refs["picks"] as Dictionary)["chair"] = AABB(CHAIR_AT + Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 1.1, 0.8))


# ---------------------------------------------------------------- 깔개

func _rug() -> void:
	var k := RoomKit.new()
	var n := RUG_COLS.size() * 2 + 2
	var rx := 0.95
	var rz := 0.68
	for r in range(n, 0, -1):
		var f := float(r) / float(n)
		var c: Color = RUG_COLS[(n - r) % RUG_COLS.size()]
		var t := Transform3D(Basis.from_scale(Vector3(rx * f, 1.0, rz * f)), RUG_AT + Vector3(0, 0.004 + 0.0004 * float(n - r), 0))
		k.cyl(1.0, 0.008, c, t, 28, 0.0, -1.0, true, false)
	refs["rug"] = k.instance(_root, "Rug", _mat, false)


# ---------------------------------------------------------------- 침대

func _bed() -> void:
	var bed := _node(_root, "Bed")
	refs["bed"] = bed
	var k := RoomKit.new()
	var w := BED_X1 - BED_X0
	var l := BED_Z1 - BED_Z0
	var cx := (BED_X0 + BED_X1) * 0.5
	var cz := (BED_Z0 + BED_Z1) * 0.5
	# 틀, 다리, 요, 이불, 담요 띠, 베개
	k.box(Vector3(w, 0.16, l), BED_WOOD, RoomKit.xf(cx, 0.26, cz), 0.04, 0.08)
	for sx in [BED_X0 + 0.04, BED_X1 - 0.04]:
		for sz in [BED_Z0 + 0.05, BED_Z1 - 0.05]:
			k.box(Vector3(0.07, 0.2, 0.07), BED_WOOD.darkened(0.15), RoomKit.xf(sx, 0.1, sz), 0.025)
	k.box(Vector3(w - 0.08, 0.17, l - 0.1), Color(0.92, 0.9, 0.84), RoomKit.xf(cx, 0.42, cz), 0.07, 0.1)
	k.box(Vector3(w - 0.06, 0.1, l * 0.66), QUILT, RoomKit.xf(cx, 0.5, BED_Z1 - 0.05 - l * 0.33), 0.045, 0.14)
	k.box(Vector3(w - 0.04, 0.115, 0.24), Color(0.82, 0.74, 0.62), RoomKit.xf(cx, 0.5, BED_Z1 - 0.2), 0.045, 0.1)
	for i in 4:
		k.box(Vector3(0.022, 0.116, 0.24), Color(0.72, 0.3, 0.22), RoomKit.xf(cx - 0.3 + i * 0.2, 0.5, BED_Z1 - 0.2), 0.01)
	k.box(Vector3(0.66, 0.12, 0.34), LINEN, RoomKit.xf(cx, 0.55, BED_Z0 + 0.3), 0.055, 0.16)
	# 머리판(뒷벽 쪽, 살)과 발판
	k.box(Vector3(w, 0.07, 0.07), BED_WOOD, RoomKit.xf(cx, 0.95, BED_Z0 + 0.04), 0.03)
	k.box(Vector3(w, 0.08, 0.07), BED_WOOD, RoomKit.xf(cx, 0.43, BED_Z0 + 0.04), 0.03)
	for i in 8:
		k.box(Vector3(0.05, 0.52, 0.05), BED_WOOD.lightened(0.04), RoomKit.xf(BED_X0 + 0.1 + i * ((w - 0.2) / 7.0), 0.7, BED_Z0 + 0.04), 0.02)
	k.box(Vector3(w, 0.4, 0.07), BED_WOOD, RoomKit.xf(cx, 0.4, BED_Z1 - 0.03), 0.03)
	k.instance(bed, "Body", _mat)
	(refs["picks"] as Dictionary)["bed"] = AABB(Vector3(BED_X0 - 0.03, 0.0, BED_Z0), Vector3(w + 0.06, 1.0, l + 0.04))


# ---------------------------------------------------------------- 침대 옆 탁자와 등불

func _table_lamp() -> void:
	var tx := BED_X0 - 0.27
	var tz := RoomCfg.z0() + 0.2
	var k := RoomKit.new()
	var w := Color(0.52, 0.34, 0.21)
	k.box(Vector3(0.36, 0.04, 0.32), w.lightened(0.05), RoomKit.xf(tx, 0.64, tz), 0.015)
	k.box(Vector3(0.32, 0.03, 0.28), w, RoomKit.xf(tx, 0.28, tz), 0.012)
	for sx: float in [-0.15, 0.15]:
		for sz: float in [-0.13, 0.13]:
			k.box(Vector3(0.04, 0.64, 0.04), w.darkened(0.1), RoomKit.xf(tx + sx, 0.32, tz + sz), 0.016)
	k.box(Vector3(0.2, 0.04, 0.15), Color(0.28, 0.4, 0.34), RoomKit.xf(tx, 0.31, tz), 0.015)  # 책
	k.box(Vector3(0.18, 0.03, 0.14), Color(0.62, 0.4, 0.3), RoomKit.xf(tx + 0.01, 0.345, tz), 0.012)
	# 등불: 놋쇠 받침, 유리 통, 갓, 손잡이
	var ly := 0.66
	k.cyl(0.05, 0.03, BRASS.darkened(0.15), RoomKit.xf(tx, ly + 0.015, tz), 12, 0.1)
	k.cyl(0.055, 0.025, BRASS, RoomKit.xf(tx, ly + 0.2, tz), 12, 0.1, 0.03)
	k.cyl(0.012, 0.05, BRASS, RoomKit.xf(tx, ly + 0.24, tz), 8, 0.0)
	k.instance(_root, "Table", _mat)
	var gmat := RoomKit.flat(Color(1.0, 0.82, 0.5, 0.9), 0.0)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.74, 0.38)
	gmat.emission_energy_multiplier = 0.0
	refs["lamp_glass"] = gmat
	var gl := MeshInstance3D.new()
	gl.name = "LampGlass"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.045
	cm.height = 0.155
	cm.radial_segments = 12
	gl.mesh = cm
	gl.material_override = gmat
	gl.position = Vector3(tx, ly + 0.1, tz)
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(gl)
	refs["lamp_at"] = Vector3(tx, ly + 0.14, tz + 0.04)
	refs["lamp_glass_node"] = gl


# ---------------------------------------------------------------- 장작

func _wood_pile() -> void:
	var k := RoomKit.new()
	var X0 := RoomCfg.x0()
	var cz := STOVE_AT.z + 0.78
	var layout := [[-0.14, 0.07], [0.0, 0.07], [0.14, 0.07], [-0.07, 0.2], [0.07, 0.2], [0.0, 0.33]]
	for p in layout:
		var cx := X0 + 0.2
		var z: float = cz + float(p[0])
		var y: float = p[1]
		var rad := 0.066
		var c := _vary(LOG, 0.3)
		k.cyl(rad, 0.4, c, RoomKit.xf(cx, y, z, 0, 0, PI * 0.5), 10, 0.12, -1.0, false, false)
		for sd: float in [-1.0, 1.0]:
			k.cyl(rad * 0.96, 0.012, LOG_END, RoomKit.xf(cx + sd * 0.2, y, z, 0, 0, PI * 0.5), 10, 0.05)
	refs["wood"] = k.instance(_root, "Wood", _mat)


# ---------------------------------------------------------------- 사진을 거는 무명실 두 줄

func _line() -> void:
	var k := RoomKit.new()
	var Z0 := RoomCfg.z0()
	var x0 := RoomCfg.photo_x0() - 0.06
	var x1 := RoomCfg.photo_x1() + 0.06
	var thread := Color(0.82, 0.72, 0.55)
	for row in 2:
		var y: float = RoomCfg.PHOTO_Y[row]
		var segs := 12
		for i in segs:
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var p0 := Vector3(lerpf(x0, x1, t0), y - 0.05 * sin(t0 * PI), Z0 + 0.018)
			var p1 := Vector3(lerpf(x0, x1, t1), y - 0.05 * sin(t1 * PI), Z0 + 0.018)
			var mid := (p0 + p1) * 0.5
			var ang := atan2(p1.y - p0.y, p1.x - p0.x)
			var ln := p0.distance_to(p1)
			k.cyl(0.0035, ln + 0.004, thread, RoomKit.xf(mid.x, mid.y, mid.z, 0, 0, ang - PI * 0.5), 5, 0.0)
		# 못 둘
		for sd in [x0, x1]:
			k.cyl(0.008, 0.03, Color(0.3, 0.2, 0.13), RoomKit.xf(sd, y + 0.004, Z0 + 0.022, PI * 0.5, 0, 0), 6, 0.0)
	# 집게: 칸마다 하나
	for i in RoomRules.cap():
		var p := RoomRules.slot_pos(i)
		k.box(Vector3(0.016, 0.05, 0.012), Color(0.68, 0.48, 0.3), RoomKit.xf(p.x, p.y + 0.03 + 0.022, Z0 + 0.026, 0, 0, RoomRules.slot_tilt(i)), 0.005)
	refs["line"] = k.instance(_root, "Line", _mat, false)
	# 사진이 없을 때의 빈 벽에도 어색하지 않게: 맨 끝 칸(아래줄 끝)에 마른 풀다발. 그 칸에 사진이 걸리면 감춤
	var d := RoomKit.new()
	var last := RoomRules.slot_pos(RoomRules.cap() - 1)
	for j in 5:
		var a := (j - 2) * 0.12
		d.cyl(0.004, 0.2, Color(0.72, 0.6, 0.38).lightened(0.03 * j), RoomKit.xf(last.x + sin(a) * 0.1, last.y - 0.1, Z0 + 0.04, 0, 0, a), 5, 0.0)
		d.ball(Vector3(0.01, 0.034, 0.01), Color(0.65, 0.5, 0.32), RoomKit.xf(last.x + sin(a) * 0.19, last.y - 0.21, Z0 + 0.04, 0, 0, a), 3, 5, 0.0)
	d.ball(Vector3(0.02, 0.02, 0.02), Color(0.5, 0.36, 0.26), RoomKit.xf(last.x, last.y - 0.01, Z0 + 0.04), 3, 6, 0.0)
	refs["decor"] = d.instance(_root, "DriedGrass", _mat, false)
	# 위줄 맨 앞 칸에는 작은 종이 쪽지(빈 벽에서 사진 걸 자리를 일러 줌). 사진이 걸리면 감춤
	var tg := RoomKit.new()
	var first := RoomRules.slot_pos(0)
	tg.box(Vector3(0.1, 0.075, 0.004), Color(0.9, 0.85, 0.72), RoomKit.xf(first.x, first.y - 0.02, Z0 + 0.03, 0, 0, 0.05), 0.003, 0.05)
	tg.box(Vector3(0.062, 0.006, 0.002), Color(0.55, 0.42, 0.3), RoomKit.xf(first.x, first.y - 0.005, Z0 + 0.034, 0, 0, 0.05), 0.002, 0.0)
	tg.box(Vector3(0.05, 0.006, 0.002), Color(0.55, 0.42, 0.3), RoomKit.xf(first.x, first.y - 0.025, Z0 + 0.034, 0, 0, 0.05), 0.002, 0.0)
	refs["tag"] = tg.instance(_root, "Tag", _mat, false)
	# 사진 벽 누르는 자리: 줄 둘과 그 둘레
	(refs["picks"] as Dictionary)["wall"] = AABB(Vector3(RoomCfg.photo_x0() - 0.1, 1.04, Z0), Vector3(RoomCfg.photo_x1() - RoomCfg.photo_x0() + 0.2, 0.7, 0.35))
