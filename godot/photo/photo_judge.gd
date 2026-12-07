class_name PhotoJudge
extends RefCounted
## 사진의 별 매기기(G10, 웹 판 photo.js 의 judge). 숫자는 모두 PhotoCfg(웹 판 config.js 의 photo 그대로).
## 노드 없이 셈함: 카메라의 자리와 시야, 화면 크기, 이웃 목록을 받아 틀 안의 이웃 하나를 정해 별을 매김.
## 투영도 직접 셈해서(웹 판처럼 세로 시야 기준) 창이 없어도 같은 값이 나옴.
##
## 별은 셋이고 하나씩 따로 붙음.
##   거리: 찍힌 이웃(무리 장면이면 무리 전체)이 틀의 높이나 너비를 fill[0]~fill[1] 만큼 채움
##   구도: 몸 전체가 틀 가장자리에서 틀 높이의 edge 안쪽에 들고, 뒷모습(보는 쪽과 나를 향한 쪽의 코사인이 back 보다 작음)이 아님
##   몸짓: 그 이웃이 다다른 단계까지의 장면 가운데 하나를 지금 보이고 있음. 나를 알아채 경계하면 안 붙음
## 놀라 날아가거나 물러나는 이웃은 사진을 망침(ruined, 별 없음).

const U := ActorCfg.U


## 화면 가운데의 3:2 틀(화면 화소). 웹 판 PH.frame
static func frame(view: Vector2) -> Rect2:
	var fh := view.y * PhotoCfg.frame_h()
	var fw := fh * 1.5
	if fw > view.x * PhotoCfg.frame_h():
		fw = view.x * PhotoCfg.frame_h()
		fh = fw / 1.5
	return Rect2((view.x - fw) / 2.0, (view.y - fh) / 2.0, fw, fh)


## 이웃의 몸을 감싸는 상자(세계 좌표). 모형의 그물 상자를 합침. 모형이 없으면 서 있는 자리 둘레의 작은 상자
static func body_aabb(a: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var model: Variant = a.get("model")
	var root: Node = model if model is Node else a
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	if first:
		var p := a.global_position
		return AABB(p - Vector3(0.25, 0.0, 0.25), Vector3(0.5, 0.6, 0.5))
	return out


## 이웃 하나가 화면에서 차지하는 네모(화소). 카메라 뒤에 있으면 {}. cam_xf 는 카메라의 세계 변환, fov 는 세로 시야(도)
static func rect_of(box: AABB, cam_xf: Transform3D, fov: float, view: Vector2) -> Dictionary:
	var inv := cam_xf.affine_inverse()
	var th := tan(deg_to_rad(fov) * 0.5)
	var aspect := view.x / view.y
	var x0 := 1e9
	var y0 := 1e9
	var x1 := -1e9
	var y1 := -1e9
	for i in 8:
		var c := Vector3(box.end.x if i & 1 else box.position.x, box.end.y if i & 2 else box.position.y, box.end.z if i & 4 else box.position.z)
		var l := inv * c
		if l.z > -0.02:
			return {}
		var nx := l.x / (-l.z) / (th * aspect)
		var ny := l.y / (-l.z) / th
		var px := (nx + 1.0) / 2.0 * view.x
		var py := (1.0 - ny) / 2.0 * view.y
		x0 = minf(x0, px)
		x1 = maxf(x1, px)
		y0 = minf(y0, py)
		y1 = maxf(y1, py)
	return {"x0": x0, "y0": y0, "x1": x1, "y1": y1, "cx": (x0 + x1) / 2.0, "cy": (y0 + y1) / 2.0, "mid": box.get_center()}


## 땅이나 바위, 나무 줄기에 가렸는가(풀과 물은 가리지 않는 것으로 봄). 웹 판은 모형 그물에 빛줄기를 쏘았지만,
## 고도 판의 땅과 물건에는 충돌 모양이 없어서 땅 높이를 따라 걸으며(0.4m 간격) 잼. 바위와 나무는 world.solids_near 의 둥근 막힘(2.5m 높이까지)
static func hidden(world: Variant, from: Vector3, to: Vector3) -> bool:
	if world == null:
		return false
	var d := to - from
	var l := d.length()
	if l < 0.8:
		return false
	var step := 0.4
	var n := int((l - 0.6) / step)
	for i in range(1, n + 1):
		var p := from + d * ((0.3 + i * step) / l)
		if p.y < float(world.height_at(p.x, p.z)) - 0.02:
			return true
	if world.has_method("solids_near"):
		var seen := {}
		var k := 0.0
		while k < l:
			var p := from + d * (k / l)
			for s: Vector3 in world.solids_near(p.x, p.z):
				if seen.has(s):
					continue
				seen[s] = true
				if _seg_hits_solid(from, to, s, world):
					return true
			k += 3.0
	return false


static func _seg_hits_solid(from: Vector3, to: Vector3, s: Vector3, world: Variant) -> bool:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var c := Vector2(s.x, s.y)
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 1e-6:
		return false
	var t := clampf((c - a).dot(ab) / len2, 0.0, 1.0)
	if t < 0.02 or t > 0.98:
		return false
	if (a + ab * t).distance_to(c) > s.z:
		return false
	var y := from.y + (to.y - from.y) * t
	return y < float(world.height_at(c.x, c.y)) + 2.5


## 이웃이 보는 쪽(땅 위의 방향 x, z). 고도 판의 모형은 모두 +Z 가 앞
static func facing(a: Node3D) -> Vector2:
	var yaw: float = float(a.get("yaw")) if a.get("yaw") != null else a.rotation.y
	return Vector2(sin(yaw), cos(yaw))


## 그 이웃이 지금 그 장면을 보이고 있는가(웹 판 shows). in_frame 은 틀 안에 든 같은 종의 수
static func shows(a: Node3D, sc: Dictionary, in_frame: int) -> bool:
	match String(sc.t):
		"scan":
			return a.state == "scan"
		"feed":
			return a.mode == "feed"
		"stroll":
			return a.state == "stroll" and float(a.walking) > 0.3
		"rest":
			return a.mode == "rest"
		"dance":
			return a.state == "dance"
		"perch":
			if a.move == "hover":
				return int(a.stage) == 1
			return not is_nan(float(a.perch_y)) or a.mode == "idle"
		"hover":
			return a.move == "hover" and int(a.stage) >= 2 and float(a.alt) > 0.5 * U
		"dive":
			return a.move == "hover" and int(a.stage) == 3 and fmod(float(a.dive), 14.0) > 12.0
		"group":
			return in_frame >= int(sc.n)
		"grow":
			return int(a.stage) == int(sc.k)
	return true


## 별을 매김. actors 는 Actor 같은 노드들(Actor 의 sp, state, mode, move, stage, walking, alt, dive, perch_y, gone, guest, intruder, leaving),
## world 는 가림을 셀 땅(WorldRoot, 없으면 안 가림), has_tele 는 망원 렌즈를 가졌는가(귀띔 글에만 씀), zoom 은 끼운 렌즈의 배율.
## stage_of(종 id) 는 그 종이 다다른 단계(없으면 Game.sim.stage)
## 돌려주는 것: {none: true}(틀 안에 이웃이 없음) 또는
##   {sp, scene: {} 또는 장면, st: 별 수, star: {dist, comp, pose}, tip, q: 견줄 점수, aware, fill, ruined?}
static func judge(cam_xf: Transform3D, fov: float, view: Vector2, actors: Array, world: Variant, zoom: float, has_tele: bool, stage_of: Callable = Callable()) -> Dictionary:
	var F := frame(view)
	var edge_m := PhotoCfg.edge() * F.size.y
	var cand: Array = []
	for a: Node3D in actors.filter(func(x: Variant) -> bool: return is_instance_valid(x)):
		if bool(a.gone) or bool(a.guest) or bool(a.intruder) or not a.is_visible_in_tree():
			continue
		var r := rect_of(body_aabb(a), cam_xf, fov, view)
		if r.is_empty():
			continue
		if not (r.cx > F.position.x and r.cx < F.end.x and r.cy > F.position.y and r.cy < F.end.y):
			continue
		if hidden(world, cam_xf.origin, r.mid):
			continue
		var size := maxf((r.y1 - r.y0) / F.size.y, (r.x1 - r.x0) / F.size.x)
		var off := Vector2((r.cx - (F.position.x + F.size.x / 2.0)) / (F.size.x / 2.0), (r.cy - (F.position.y + F.size.y / 2.0)) / (F.size.y / 2.0)).length()
		cand.append({"a": a, "r": r, "size": size, "off": off, "score": size * (1.0 - 0.5 * minf(1.0, off))})
	if cand.is_empty():
		return {"none": true}
	Num.stable_sort(cand, func(p: Dictionary, q: Dictionary) -> int: return int(signf(float(q.score) - float(p.score))))
	var main: Dictionary = cand[0]
	var a: Node3D = main.a
	var sp_id := String(a.sp)
	var kind := String(a.kind)
	var mates: Array = cand.filter(func(c: Dictionary) -> bool: return c.a.sp == sp_id)
	var stage: int = int(stage_of.call(sp_id)) if stage_of.is_valid() else int(Game.sim.stage(sp_id))
	# 놀라서 날아가는 중이면 사진을 망친다
	if a.state == "fly" and not bool(a.leaving):
		return {"sp": sp_id, "ruined": true, "tip": "놀라 날아가 버렸어요"}
	if a.state == "away":
		return {"sp": sp_id, "ruined": true, "tip": "놀라 물러나는 뒷모습이에요"}
	var aware: bool = a.state == "alert"  # 나를 알아채고 경계한다
	# 몸짓: 높은 단계의 장면부터 본다
	var scene: Variant = null
	var scs := PhotoScenes.of(sp_id)
	if not aware:
		for i in range(scs.size() - 1, -1, -1):
			var sc: Dictionary = scs[i]
			if int(sc.stage) > maxi(1, stage):
				continue
			var hit: bool = mates.size() >= int(sc.n) if String(sc.t) == "group" else shows(a, sc, mates.size())
			if hit:
				scene = sc
				break
	# 무리 장면이면 무리 전체로 거리와 구도를 본다
	var group: Array = mates if scene != null and String((scene as Dictionary).t) == "group" else [main]
	var R := {"x0": 1e9, "y0": 1e9, "x1": -1e9, "y1": -1e9}
	for c: Dictionary in group:
		R.x0 = minf(R.x0, c.r.x0)
		R.y0 = minf(R.y0, c.r.y0)
		R.x1 = maxf(R.x1, c.r.x1)
		R.y1 = maxf(R.y1, c.r.y1)
	var fill := maxf((R.y1 - R.y0) / F.size.y, (R.x1 - R.x0) / F.size.x)
	var inside: bool = R.x0 > F.position.x + edge_m and R.x1 < F.end.x - edge_m and R.y0 > F.position.y + edge_m and R.y1 < F.end.y - edge_m
	var f := facing(a)
	var to_cam := Vector2(cam_xf.origin.x - a.global_position.x, cam_xf.origin.z - a.global_position.z)
	var tl := maxf(to_cam.length(), 1e-6)
	var face := f.dot(to_cam) / tl
	var back_turned: bool = (kind == "bird" or kind == "mammal") and a.move != "hover" and a.state != "fly" and a.state != "land" and face < PhotoCfg.back()
	var star := {"dist": fill >= PhotoCfg.fill_lo() and fill <= PhotoCfg.fill_hi(), "comp": inside and not back_turned, "pose": scene != null}
	var st := (1 if star.dist else 0) + (1 if star.comp else 0) + (1 if star.pose else 0)
	var tip := ""
	if aware:
		tip = "나를 보고 있어요. 조금 물러나요"
	elif not star.dist:
		if fill < PhotoCfg.fill_lo():
			tip = "멀어요. 망원 렌즈가 있으면 크게 담겨요" if zoom < 2.0 and not has_tele else "조금 더 크게 담아 봐요"
		else:
			tip = "너무 꽉 찼어요"
	elif not star.comp:
		tip = "뒷모습이에요" if back_turned else "몸이 틀에 잘렸어요"
	elif not star.pose:
		tip = "몸짓을 기다려 봐요"
	# 같은 별 안에서 견줄 점수: 알맞은 크기(틀의 절반쯤)와 가운데에 가까울수록
	var q := st + 0.3 * (1.0 - minf(1.0, absf(fill - 0.55) / 0.55)) + 0.2 * (1.0 - minf(1.0, float(main.off))) + (int((scene as Dictionary).stage) * 0.05 if scene != null else 0.0)
	return {"sp": sp_id, "scene": scene, "st": st, "star": star, "tip": tip, "q": q, "aware": aware, "fill": fill}
