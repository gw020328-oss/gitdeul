extends RefCounted
## 오프닝 넷째 컷의 세 장면을 찍는 대본(GD-46). film.gd 가 부름.
## 트레일러(가지 test/GD-0-trailer 의 godot/tools/trailer/reel.gd)의 세 컷을 단추 없이, 천천히 움직이는 카메라로 다시 찍음
##   stream  트레일러 "07_수달": 냇물을 헤엄치는 수달 둘
##   forest  트레일러 "08_하늘다람쥐_느린": 줄기에서 줄기로 활공하는 하늘다람쥐
##   coast   트레일러 "26_물범_미끄러짐": 바위에서 물로 미끄러져 드는 점박이물범
## 이웃은 게임의 규칙과 몸짓대로 움직이고, 물범만 도구가 몸을 이끎(게임의 물범은 물로 드는 동작이 굳어 보임. 트레일러와 같은 길)
## 숫자는 명령줄에서 바꿀 수 있음(--dist=6 처럼. make.py 의 CLIPS 가 고른 값)

const DT := 1.0 / 30.0
## 켜진 그림의 크기(찍는 창은 이보다 커서 줄이며 가장자리가 고와짐)
const OUT := Vector2i(1280, 720)

const RING_SHADER := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float age = 0.0;
uniform float gain = 0.5;
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float front = mix(0.15, 0.92, age);
	float env = exp(-pow((r - front) / 0.10, 2.0)) + 0.5 * exp(-pow((r - front * 0.55) / 0.08, 2.0));
	float wave = sin((r - front) * 34.0);
	ALBEDO = wave > 0.0 ? vec3(1.0, 0.98, 0.94) : vec3(0.16, 0.2, 0.26);
	ALPHA = abs(wave) * env * (1.0 - age) * (1.0 - smoothstep(0.9, 1.0, r)) * gain;
}"


## 물범의 몸을 굽힘(뒤쪽 몸통 n4, 꼬리 n6, 머리 n8). 앞쪽이 먼저 숙고 뒤쪽은 바위에 붙어 따라감
class SealBend extends SkeletonModifier3D:
	var rear := 0.0
	var tail := 0.0
	var head := 0.0

	func _process_modification() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		for it in [["n4", rear], ["n6", tail], ["n8", head]]:
			var i := sk.find_bone(it[0])
			if i < 0 or is_zero_approx(it[1]):
				continue
			var g := sk.get_bone_global_pose(i)
			sk.set_bone_global_pose(i, Transform3D(Basis(Vector3.RIGHT, it[1]) * g.basis, g.origin))


var tree: SceneTree
var main: Node
var game: Node
var world: Node3D
var w  # WalkMode
var actors
var cam: Camera3D
var sent := 0
var opt := {}
var _dir := ""
var _every := 1
var _n := 0
var _rolling := false


func shoot(t: SceneTree, args: Dictionary) -> void:
	tree = t
	opt = args
	_dir = str(args.get("dir", ""))
	_every = int(args.get("every", "1"))
	await call("s_" + str(args.get("clip", "")))
	if main != null:
		main.free()


func num(k: String, d: float) -> float:
	return float(opt.get(k, d))


# ---------------------------------------------------------------- 차리기와 찍기

func stage(zone: String, sp: String, cell: String, clock: float) -> Actor:
	game = tree.root.get_node("Game")
	ShotKit.apply_tier(tree, "pc_high")
	await ShotKit.set_window_size(tree, Vector2i(1920, 1080))
	game.new_game("지킴이", "보호구역")
	var st: Dictionary = game.state
	st.tut = {"done": true, "step": 0}
	for z in st.z:
		st.z[z].open = true
		st.z[z].here = {}
		st.z[z].trash = []
		st.z[z].traces = []
	st.z[zone].guest = null
	st.z[zone].intruder = null
	st.z[zone].here[sp] = {"cell": cell}
	st.met[sp] = true
	st.rec[sp] = 1
	st.seen[sp] = 1
	st.comfort[sp] = float(game.cfg.comfort.settle)
	st.zone = zone
	st.day = int(num("day", 4))
	st.clock = clock * float(game.cfg.dayLen)
	game.sim.reset_phase()
	game.mode = "tend"
	main = (load("res://main.tscn") as PackedScene).instantiate()
	main.name = "Main"
	tree.root.add_child(main)
	await tree.process_frame
	world = main.get_node("World")
	w = main.get_node("Modes/Walk")
	actors = main.get_node("Actors")
	# 번짐은 폰 단계에 없는 효과라 끔
	world.env.glow_enabled = false
	game.set_mode("walk")
	for i in 4:
		await tree.process_frame
	w.switch.finish()
	w.set_third("")
	if num("light", -1.0) >= 0.0:
		world.follow_clock = false
		world.set_time(num("light", 0.7))
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 400.0
	tree.root.add_child(cam)
	for n in main.find_children("*", "CanvasLayer", true, false):
		if n.name != "Vignette":
			(n as CanvasLayer).visible = false
	var l: Array = actors.of_species(sp)
	if l.is_empty():
		printerr("이웃이 서지 않음: " + sp)
		return null
	return l[int(num("who", 0)) % l.size()]


## 사람(이웃이 알아채는 자리)을 p 에 세움
func stand(p: Vector2, to: Vector2) -> void:
	w.stop_route()
	w.pos = p
	var d := (to - p).normalized()
	w.yaw = atan2(-d.x, -d.y)
	w.eye_y = w.stand_y() + w.cfg.eye
	w.step(0.0)


func spot(c: Vector2, dist: float, ang: float) -> Vector2:
	var zv: Object = (load("res://tools/shots/zone_view.gd") as GDScript).new()
	for i in 72:
		var a := deg_to_rad(ang) + TAU * i / 72.0
		var p := c + Vector2(cos(a), sin(a)) * dist
		if w.body.ok_spot(p.x, p.y) and w.world.hide_at(p.x, p.y) == "" and zv._clear_of_solids(w, p) and zv._sees(w, p, c):
			print("SPOT ang=%.0f p=%s" % [rad_to_deg(a), p])
			return p
	printerr("설 자리를 못 찾음")
	return c + Vector2(dist, 0)


func sun2() -> Vector2:
	var z: Vector3 = world.sun.global_transform.basis.z
	return Vector2(z.x, z.z).normalized()


## 카메라: eye 에서 at 을 봄. u(0~1)에 따라 옆으로 --dolly 미터, 앞으로 --push 미터 천천히 옮김. 화각은 --fov
func look(eye: Vector3, at: Vector3, u: float) -> void:
	var f := (at - eye).normalized()
	var side := f.cross(Vector3.UP).normalized()
	cam.fov = num("fov", 24.0)
	cam.global_position = eye + side * num("dolly", 0.5) * (u - 0.5) + f * num("push", 0.4) * u
	cam.look_at(at)
	cam.make_current()


func tick() -> void:
	await tree.process_frame
	if not _rolling:
		return
	RenderingServer.force_draw(false, DT)
	if _n % _every == 0:
		var img := tree.root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(OUT.x, OUT.y, Image.INTERPOLATE_LANCZOS)
		img.save_png(_dir.path_join("%04d.png" % _n))
		sent += 1
	_n += 1


func run(sec: float, each: Callable) -> void:
	var n := int(round(sec / DT))
	for i in n:
		each.call(float(i) / maxf(1.0, n - 1), i * DT)
		await tick()


## 찍기 전에 돌려 그림자와 알갱이가 자리 잡게 함
func warm(sec: float, each: Callable) -> void:
	await run(sec, each)
	for i in 6:
		await tree.process_frame
		RenderingServer.force_draw(false, DT)
	_rolling = true


func gnd(p: Vector2) -> float:
	return world.height_at(p.x, p.y)


# ---------------------------------------------------------------- 냇가

func s_stream() -> void:
	var a := await stage("stream", "otter", str(opt.get("cell", "0,0")), num("clock", 0.66))
	if a == null:
		return
	var l: Array = actors.of_species("otter")
	var mid := func() -> Vector3:
		var s := Vector3.ZERO
		for o in l:
			s += o.global_position
		return s / l.size()
	var c: Vector3 = mid.call()
	var p := spot(Vector2(c.x, c.z), num("dist", 6.0), num("ang", 45.0))
	stand(p, Vector2(c.x, c.z))
	var eye := Vector3(p.x, gnd(p) + num("eye", 1.3), p.y)
	var at := [c]
	await warm(num("wait", 1.5), func(_u, _t):
		at[0] = mid.call()
		look(eye, at[0] + Vector3(0, num("up", 0.2), 0), 0.0))
	print("OTTER ", l.map(func(o): return [o.state, o.p, o.meshy]))
	await run(num("sec", 3.6), func(u, _t):
		at[0] = (at[0] as Vector3).lerp(mid.call(), DT * num("rate", 1.2))
		look(eye, at[0] + Vector3(0, num("up", 0.2), 0), u))


# ---------------------------------------------------------------- 숲

## 두 자리 사이에 줄기나 바위가 없는가(양 끝에서 skip 미터는 안 봄)
func _open(a: Vector2, b: Vector2, skip := 0.0, pad := 0.0) -> bool:
	var n := int(a.distance_to(b) / 0.1)
	for i in range(1, n):
		var q := a.lerp(b, float(i) / n)
		if q.distance_to(b) < skip or q.distance_to(a) < skip:
			continue
		for s: Vector3 in w.world.solids_near(q.x, q.y):
			if s.z > 0.0 and Vector2(s.x, s.y).distance_to(q) < s.z + pad:
				return false
	return true


## 떠나는 나무, 닿는 나무, 그 사이의 길이 다 보이는 자리 가운데 활공이 길게 가로지르는 것을 고름(--pick 번째)
func s_forest() -> void:
	var a := await stage("forest", "flyingsquirrel", str(opt.get("cell", "-2,0")), num("clock", 0.6443))
	if a == null:
		return
	var others: Array = actors.of_species("flyingsquirrel").filter(func(o): return o != a).map(func(o): return o.p)
	var cand: Array = []
	for i in a.perches.size():
		for j in a.perches.size():
			var f := Vector2(a.perches[i].x, a.perches[i].z)
			var t := Vector2(a.perches[j].x, a.perches[j].z)
			if i == j or others.any(func(q): return q.distance_to(t) < 0.35 or q.distance_to(f) < 0.35):
				continue
			if f.distance_to(t) < num("far", 1.4) or not _open(f, t, 0.3):
				continue
			for k in 24:
				for dist: float in [3.0, 3.5, 4.0, 4.5, 5.5]:
					var dv := Vector2.from_angle(TAU * k / 24.0)
					var p := (f + t) * 0.5 + dv * dist
					var side := absf(dv.dot((t - f).normalized()))
					# 매달린 쪽에서 봐야 몸이 줄기에 안 가림
					var n0: Vector3 = a.clings[i].basis.y
					var n1: Vector3 = a.clings[j].basis.y
					var face := minf((p - f).normalized().dot(Vector2(n0.x, n0.z)), (p - t).normalized().dot(Vector2(n1.x, n1.z)))
					if face < num("face", 0.0) or side > 0.85 or not w.body.ok_spot(p.x, p.y) or w.world.hide_at(p.x, p.y) != "":
						continue
					if _open(p, f, 0.25) and _open(p, t, 0.25) and range(1, 10).all(func(u): return _open(p, f.lerp(t, u / 10.0), 0.0, 0.12 if u > 1 and u < 9 else 0.0)):
						cand.append([f.distance_to(t) / dist * (1.0 - side * 0.5) * (1.0 + face), i, j, p])
	cand.sort_custom(func(x, y): return x[0] > y[0])
	print("GLIDE cand=%d" % cand.size())
	if cand.is_empty():
		return
	var c: Array = cand[mini(int(num("pick", 23)), cand.size() - 1)]
	a.hold(int(c[1]))
	var f3: Vector3 = a.perches[int(c[1])]
	var t3: Vector3 = a.perches[int(c[2])]
	stand(c[3], a.p)
	var eye := Vector3(c[3].x, w.eye_y + num("rise", 0.0), c[3].y)
	print("GLIDE pick %s dist=%.1f len=%.1f meshy=%s" % [c, (c[3] as Vector2).distance_to(a.p), f3.distance_to(t3), a.meshy])
	var lift := Vector3(0, num("up", 0.0), 0)
	var at := [f3.lerp(t3, num("from", 0.3)) + lift]
	_shafts(eye, at[0])
	await warm(1.0, func(_u, _t): look(eye, at[0], 0.0))
	var gone := [false]
	var land := [0.0, 0.0]
	await run(num("sec", 3.6), func(u, t):
		if t >= num("go", 0.3) and not gone[0]:
			gone[0] = true
			GaitPerch._start_hop(a, t3)
			a.hop.dur = float(a.hop.dur) * num("slow", 1.0)
		# 내려앉고 --nod 초 뒤에 게임의 "고개를 돌림"(look) 몸짓을 시킴(가만히 매달려만 있지 않게)
		if gone[0] and a.hop.is_empty():
			land[0] += DT
			if land[0] >= num("nod", 0.15) and land[1] == 0.0:
				land[1] = 1.0
				a.state = "look"
				a.t = 9.0
			elif land[1] == 1.0 and land[0] >= num("nod", 0.15) + num("nodsec", 0.7):
				land[1] = 2.0
				a.state = "idle"  # 고개를 다시 내림. 끝까지 매달려 있게 다음 일은 멀리 미룸
				a.t = 9.0
		at[0] = (at[0] as Vector3).lerp(f3.lerp(t3, num("to", 0.75)) + lift, DT * num("rate", 1.2) if gone[0] else 0.0)
		look(eye, at[0], u))


## 숲의 빛줄기(ForestShafts)는 숲에 흩어져 있어 이 자리에서는 안 보임. 찍는 동안만 --shafts 가닥을 두 나무 뒤로 옮겨 놓음(기울기와 세기는 게임 그대로)
func _shafts(eye: Vector3, at: Vector3) -> void:
	var n := world.find_child("ForestShafts", true, false) as MultiMeshInstance3D
	if n == null or num("shafts", 0) <= 0:
		return
	var f := Vector3(at.x - eye.x, 0, at.z - eye.z).normalized()
	var side := f.cross(Vector3.UP)
	var down: Vector3 = -world.sun.global_transform.basis.z.normalized()
	for i in mini(int(num("shafts", 0)), n.multimesh.instance_count):
		var t := n.multimesh.get_instance_transform(i)
		var foot := eye + f * (6.0 + 1.6 * (i % 3)) + side * (-3.4 + 2.1 * i)
		foot.y = gnd(Vector2(foot.x, foot.z))
		t.origin = foot - down * ForestShafts.HEIGHT * 0.5
		n.multimesh.set_instance_transform(i, t)
	print("SHAFTS vis=%s n=%d" % [n.visible, n.multimesh.instance_count])


# ---------------------------------------------------------------- 바닷가

func s_coast() -> void:
	var a := await stage("coast", "seal", str(opt.get("cell", "-1,0")), num("clock", 0.4))
	if a == null:
		return
	var land = a.land
	actors.list.erase(a)  # 게임의 걸음새가 몸을 다시 놓지 않게
	# 해를 마주 보고 찍고, 물범은 눈길을 가로질러 감(--rel 90 이면 옆모습)
	var ang := rad_to_deg((-sun2()).angle()) + num("ang", 0.0)
	var fwd := Vector2.from_angle(deg_to_rad(ang + 180.0 + num("rel", 90.0)))
	var yaw0 := atan2(fwd.x, fwd.y)
	var p0: Vector2 = a.hole if a.hole != Vector2.ZERO else a.p
	var wy: float = land.water_y
	# 가는 길의 높이: 바위 윗면(없으면 땅). 물에서는 배가 물낯 아래 sink 미터
	const STEP := 0.05
	var g: Array[float] = []
	var edge := -1.0
	for i in 240:
		var s := i * STEP - 1.5
		var q := p0 + fwd * s
		var top: float = land.rock_top(q.x, q.y)
		var h: float = land.sample(q.x, q.y) if is_nan(top) else top
		if edge < 0.0 and s > 0.0 and h < wy - 0.02:
			edge = s
		g.append(maxf(h, wy - num("sink", 0.55)))
	if edge < 0.0:
		printerr("물에 닿는 길이 없음")
		return
	var smooth := func(half: int) -> Array:
		var out := []
		for i in g.size():
			var part := g.slice(maxi(0, i - half), mini(g.size(), i + half + 1))
			out.append(part.reduce(func(x, y): return x + y, 0.0) / part.size())
		return out
	var ys: Array = smooth.call(12)
	var gs: Array = smooth.call(3)  # 몸을 굽힐 때 쓰는 높이(바위 겉을 거의 그대로)
	var at_s := func(arr: Array, s: float) -> float:
		var f := clampf((s + 1.5) / STEP, 0.0, arr.size() - 1.001)
		return lerpf(arr[int(f)], arr[int(f) + 1], f - int(f))
	var bend := SealBend.new()
	(a.find_child("Skeleton3D", true, false) as Skeleton3D).add_child(bend)
	var sh := Shader.new()
	sh.code = RING_SHADER
	var rings: Array = []
	var ring := func(at: Vector2, r: float, life: float, gain: float) -> void:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		mi.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.render_priority = 20
		m.set_shader_parameter("gain", gain * num("ring", 2.4))
		mi.material_override = m
		world.add_child(mi)
		mi.global_position = Vector3(at.x, wy + 0.03, at.y)
		rings.append({"mi": mi, "m": m, "t": 0.0, "r": r, "life": life})
	var st := {"s": 0.0, "v": 0.0, "in": false, "wake": 0.0, "tf": 0.0, "tr": 0.0, "tt": 0.0, "set": false}
	var pose := func(t: float, dt: float) -> void:
		var s: float = st.s
		var want := 0.0
		if t >= 0.0:
			want = num("crawl", 0.6) if s < edge - 0.7 else (num("slide", 1.5) if s < edge + 0.5 else num("pace", 0.75))
		st.v += (want - st.v) * minf(1.0, dt * (5.0 if want > st.v else 2.2))
		s += st.v * dt
		st.s = s
		var wet := smoothstep(edge + 0.2, edge + 1.1, s)
		# 몸을 세 토막으로 봄: 앞쪽은 뿌리가, 뒤쪽 몸통과 꼬리는 뼈가 그 밑의 기울기를 따름
		var yp: float = at_s.call(gs, s - 0.15)
		var af := atan((at_s.call(gs, s + 0.55) - yp) / 0.7)
		var ar := atan((yp - at_s.call(gs, s - 0.6)) / 0.45)
		var ab := atan((at_s.call(gs, s - 0.6) - at_s.call(gs, s - 0.85)) / 0.25)
		var k := 1.0 if not st.set else minf(1.0, dt * 9.0)
		st.set = true
		st.tf += (af - float(st.tf)) * k
		st.tr += (ar - float(st.tr)) * k
		st.tt += (ab - float(st.tt)) * k
		var lift := 0.0
		for q in [0.0, 0.15, 0.3, 0.45]:
			lift = maxf(lift, at_s.call(gs, s - 0.15 + q) - (yp + tan(float(st.tf)) * q))
		var kb := smoothstep(0.05, 0.5, s)
		var y0 := atan((at_s.call(ys, s + 0.3) - at_s.call(ys, s - 0.3)) / 0.6) * 0.75
		var y := lerpf(at_s.call(ys, s), yp + 0.15 * sin(float(st.tf)) + minf(lift, 0.12) * 0.6, kb)
		var tilt := lerpf(-y0, -float(st.tf), kb)
		bend.rear = clampf(-(float(st.tr) - float(st.tf)), -0.6, 0.6) * kb
		bend.tail = clampf(-(float(st.tt) - float(st.tr)) * 0.7, -0.4, 0.4) * kb
		bend.head = 0.3 * smoothstep(edge - 0.9, edge - 0.2, s) * (1.0 - smoothstep(edge + 0.1, edge + 0.9, s)) if t >= 0.0 else 0.0
		tilt += -0.14 * wet + sin(t * 2.3 + 0.8) * 0.02 * wet
		y += sin(t * 2.3) * 0.012 * wet
		a.p = p0 + fwd * s
		a.position = Vector3(a.p.x, y - 0.008, a.p.y)
		a.rotation = Vector3(tilt, yaw0, 0.0)
		if a.anim != null:
			if t < 0.0 or s > edge + 0.6:
				a.anim.play("rest" if t < 0.0 else "idle", 1.0)
			else:
				a.anim.play("move", 1.4)
		if not st.in and s > edge - 0.15:
			st.in = true
			ring.call(p0 + fwd * (edge + 0.35), 1.5, 2.4, 0.6)
		if st.in:
			st.wake += dt
			if st.wake > 0.5:
				st.wake = 0.0
				ring.call(p0 + fwd * (s + 0.25), 0.8, 1.6, 0.4)
		for r in rings:
			r.t += dt
			var age := clampf(float(r.t) / float(r.life), 0.0, 1.0)
			var kr: float = float(r.r) * lerpf(0.3, 1.0, age)
			(r.mi as MeshInstance3D).scale = Vector3(kr, 1.0, kr)
			(r.m as ShaderMaterial).set_shader_parameter("age", age)
	var mid := p0 + fwd * edge * 0.6
	var cp := spot(mid, num("dist", 9.0), ang)
	stand(cp, mid)
	var eye := Vector3(cp.x, wy + num("eye", 1.4), cp.y)
	print("SEAL edge=%.2f top=%.2f water=%.2f meshy=%s" % [edge, at_s.call(ys, 0.0) - wy, wy, a.meshy])
	var ls := [edge * num("mid", 0.6)]
	var aim := func(u: float) -> void:
		var q: Vector2 = p0 + fwd * float(ls[0])
		look(eye, Vector3(q.x, wy + num("up", 0.35), q.y), u)
	await warm(1.5, func(_u, _t):
		pose.call(-1.0, 0.0)
		aim.call(0.0))
	# --lead: 이만큼 이미 움직인 데서 시작함(첫 프레임부터 움직이게)
	for i in int(num("lead", 0.4) / DT):
		pose.call(i * DT, DT)
		await tree.process_frame
	await run(num("sec", 3.6), func(u, t):
		pose.call(t + num("lead", 0.4), DT)
		ls[0] += (float(st.s) + 0.4 - ls[0]) * minf(1.0, DT * num("rate", 0.9))
		aim.call(u))

