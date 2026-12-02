extends TestCase
## 이웃 모형 glb(assets/animals/)마다 몸짓 토막 이름을 찾음(G5). 이름은 G6(이웃의 움직임)이 부르는 약속임.
##   모든 모형: idle, feed, alert, move, rest. 날 수 있는 새(간단한 모형): fly 도 있음
##   토막 이름 끝의 -loop 는 가져올 때 고도가 떼고 loop_mode 를 선형(반복)으로 바꿈
## 목록은 assets/animals/manifest.json(tools/bake 가 씀)과 견줌.

const DIR := "res://assets/animals/"
const NEED := ["idle", "feed", "alert", "move", "rest"]
## 이웃 36종 + 불청객 5종(demo/CONTRACT.md). 풀은 단계마다 파일이 따로(_s1~_s3)
const IDS := ["crane", "stork", "swan", "kestrel", "beangoose", "wfgoose", "mallard", "eoreumchi", "gamdol", "otter", "mandarin", "ssogari", "ayu", "pirami", "galgyeoni", "beodeulchi",
	"goral", "flyingsquirrel", "scopsowl", "hawkowl", "badger", "roedeer", "chipmunk", "redsquirrel", "hare", "ghostcrab", "spoonbillsandpiper", "seal", "rugosa", "fiddler", "sandbubbler",
	"spoonbill", "reed", "suaeda", "mudcrab", "heron", "visitors", "bass", "bluegill", "sika", "spartina"]
const PLANTS := ["rugosa", "reed", "suaeda", "spartina"]
## 날갯짓(fly)을 가진 새 13종
const FLYERS := ["crane", "stork", "swan", "kestrel", "beangoose", "wfgoose", "mallard", "mandarin", "scopsowl", "hawkowl", "spoonbillsandpiper", "spoonbill", "heron"]
const MESHY := ["crane", "stork", "swan"]


func _manifest() -> Dictionary:
	var f := FileAccess.open(DIR + "manifest.json", FileAccess.READ)
	if f == null:
		return {}
	return (JSON.parse_string(f.get_as_text()) as Dictionary).get("models", {})


func _files_for(id: String) -> Array[String]:
	var out: Array[String] = []
	if id in PLANTS:
		for s in [1, 2, 3]:
			out.append("%s_s%d.glb" % [id, s])
	else:
		out.append(id + ".glb")
	if id in MESHY:
		out.append(id + "_meshy_tex.glb")
		out.append(id + "_meshy_color.glb")
	return out


func _player(scene: Node) -> AnimationPlayer:
	return scene.find_child("AnimationPlayer", true, false) as AnimationPlayer


func test_마흔한_가지가_다_있음() -> bool:
	var M := _manifest()
	ok(M.size() > 0, "manifest.json 이 있음")
	eq(IDS.size(), 41, "이름표 수")
	for id in IDS:
		for f in _files_for(id):
			ok(M.has(f), "%s 가 manifest 에 있음" % f)
			ok(FileAccess.file_exists(DIR + f), "%s 파일이 있음" % f)
	return true


func test_몸짓_토막_이름() -> bool:
	var M := _manifest()
	for f in M.keys():
		var scene: Node = (load(DIR + f) as PackedScene).instantiate()
		var ap := _player(scene)
		ok(ap != null, "%s: AnimationPlayer" % f)
		if ap == null:
			scene.free()
			continue
		var names := ap.get_animation_list()
		for n in NEED:
			ok(names.has(n), "%s: 몸짓 %s" % [f, n])
		var e: Dictionary = M[f]
		var id: String = e["id"]
		var role: String = e["role"]
		var want_fly: bool = id in FLYERS and role == "simple"
		eq(names.has("fly"), want_fly, "%s: fly 는 날 수 있는 새(간단한 모형)만" % f)
		# manifest 의 몸짓 목록과 같음
		eq(names.size(), (e["clips"] as Dictionary).size(), "%s: manifest 의 몸짓 수" % f)
		for n in names:
			var a := ap.get_animation(n)
			ok(a.length > 0.0, "%s/%s: 길이가 0보다 큼" % [f, n])
			eq(a.loop_mode, Animation.LOOP_LINEAR, "%s/%s: 반복" % [f, n])
			ok(a.get_track_count() > 0, "%s/%s: 열쇠 줄이 있음" % [f, n])
		scene.free()
	return true


func test_세모_수가_manifest와_같음() -> bool:
	var M := _manifest()
	for f in M.keys():
		var scene: Node = (load(DIR + f) as PackedScene).instantiate()
		var tris := 0
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx != null and idx.size() > 0:
					tris += idx.size() / 3
				else:
					tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		eq(tris, int(M[f]["tris"]), "%s: 세모 수" % f)
		scene.free()
	return true


## 한 마리가 그리기 한두 번이 되게 면 묶음(surface)은 모형마다 하나(설계 7장의 폰 예산: 그리기 150). 간단한 모형은 뼈대 하나에 그물 하나
func test_면_묶음은_하나() -> bool:
	var M := _manifest()
	for f in M.keys():
		var scene: Node = (load(DIR + f) as PackedScene).instantiate()
		var meshes := scene.find_children("*", "MeshInstance3D", true, false)
		eq(meshes.size(), 1, "%s: 그물 하나" % f)
		var surfs := 0
		var mats := {}
		for mi in meshes:
			var m: Mesh = (mi as MeshInstance3D).mesh
			surfs += m.get_surface_count()
			for s in m.get_surface_count():
				mats[m.surface_get_material(s)] = true
		eq(surfs, int(M[f]["surfaces"]), "%s: 면 묶음" % f)
		eq(mats.size(), 1, "%s: 재질 하나" % f)
		var bones := 0
		for sk in scene.find_children("*", "Skeleton3D", true, false):
			bones += (sk as Skeleton3D).get_bone_count()
		eq(bones, int(M[f]["bones"]), "%s: 뼈 수" % f)
		scene.free()
	return true


## 크기는 미터(manifest 의 height, length, width). 그물의 처음 모습(모양 키가 0인 때)의 꼭짓점으로 잼.
## 고도의 그물 상자(get_aabb)는 모양 키가 움직이는 범위까지 넓혀 잡으므로 쓰지 않음
func test_크기와_자리() -> bool:
	var M := _manifest()
	for f in M.keys():
		var scene: Node3D = (load(DIR + f) as PackedScene).instantiate() as Node3D
		add_node(scene)
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s in m.mesh.get_surface_count():
				for v in (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					var w := m.global_transform * v
					lo = lo.min(w)
					hi = hi.max(w)
		var e: Dictionary = M[f]
		var sz := hi - lo
		near(sz.y, float(e["height"]), maxf(float(e["height"]) * 0.01, 0.0005), "%s: 키(m)" % f)
		near(sz.z, float(e["length"]), maxf(float(e["length"]) * 0.01, 0.0005), "%s: 길이(m)" % f)
		near(sz.x, float(e["width"]), maxf(float(e["width"]) * 0.01, 0.0005), "%s: 폭(m)" % f)
		near(lo.y, float(e["ground"]), 0.001, "%s: 발밑" % f)
		if e["role"] != "fish_stream":
			ok(lo.y > -0.02, "%s: 발밑이 땅 위(바닥 %.3f)" % [f, lo.y])
		scene.get_parent().remove_child(scene)
		scene.free()
	return true


## 몸짓이 정말 자세를 바꿈: 서로 다른 두 몸짓에서 마디나 모양 키의 값이 달라짐
func test_몸짓이_자세를_바꿈() -> bool:
	for f in ["crane.glb", "otter.glb", "reed_s3.glb", "pirami.glb", "crane_meshy_tex.glb", "swan_meshy_color.glb"]:
		var scene: Node3D = (load(DIR + f) as PackedScene).instantiate() as Node3D
		add_node(scene)
		var ap := _player(scene)
		var snaps: Array = []
		for clip in ["idle", "feed", "move"]:
			ap.play(clip)
			ap.seek(0.37, true)
			snaps.append(_pose(scene))
		var diff := 0.0
		for k in snaps[0].size():
			diff += absf(snaps[0][k] - snaps[1][k]) + absf(snaps[0][k] - snaps[2][k])
		ok(diff > 0.001, "%s: 몸짓마다 자세가 다름(차이 %.4f)" % [f, diff])
		scene.get_parent().remove_child(scene)
		scene.free()
	return true


func _pose(scene: Node) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for sk in scene.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		for b in skel.get_bone_count():
			var bp := skel.get_bone_pose(b)
			out.append_array([bp.origin.x, bp.origin.y, bp.origin.z, bp.basis.x.x, bp.basis.x.y, bp.basis.y.y, bp.basis.z.z, bp.basis.z.x, bp.basis.z.y])
	for n in scene.find_children("*", "Node3D", true, false):
		var t := (n as Node3D).transform
		out.append_array([t.origin.x, t.origin.y, t.origin.z, t.basis.x.x, t.basis.x.y, t.basis.y.y, t.basis.z.z, t.basis.z.x, t.basis.z.y])
		if n is MeshInstance3D:
			for b in (n as MeshInstance3D).get_blend_shape_count():
				out.append((n as MeshInstance3D).get_blend_shape_value(b))
	return out
