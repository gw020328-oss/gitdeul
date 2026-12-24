extends TestCase
## 주인공 꾸미기의 뒤쪽(GD-0 walk-ctl, walk_avatar.gd). 사람 모형의 조각(모자, 옷, 가방)마다 빛깔, 판(Game.state.avatar)에 저장,
## 블렌더 모형(같은 이름의 재질 칸)이 오면 그것을 씀, 1.0 판의 저장과 기기 설정이 그대로 열림. 화면 없이 돎.

const DT := 1.0 / 30.0
const TMP_CFG := "user://test_walk_avatar_settings.cfg"
const TMP_DIR := "user://test_walk_avatar_person/"
const FIRST := {"hat": "#DBCCA8", "coat": "#6B8566", "bag": "#8C5C3D"}


func _rig() -> WalkMode:
	# 앞선 시험이 누른 채 둔 글쇠를 뗌(test_ui_intro_typing 이 W 를 남겨, 가만히 서야 할 때 걸었음)
	for act in InputMap.get_actions():
		Input.action_release(act)
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	main.name = "Main"
	Game.new_game("", "")
	var w: WalkMode = main.get_node("Modes/Walk")
	w.set_process(false)
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	w.set_process(false)
	w.switch.finish()
	return w


func _done(w: WalkMode) -> void:
	Game.set_mode(Game.MODE_TEND)
	w.release_mouse()
	Game.new_game("", "")


## 저장은 rrggbb(한 채널 1/255)라 그만큼은 봐 줌
func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.003 and absf(a.g - b.g) < 0.003 and absf(a.b - b.b) < 0.003


func _col(a: WalkAvatar, part: String) -> Color:
	return (a.mats[part][0] as BaseMaterial3D).albedo_color


func test_임시_모형의_조각과_처음_빛깔() -> bool:
	var a := WalkAvatar.new()
	ok(not a.from_model, "기본은 임시 모형")
	eq(WalkAvatar.PARTS, ["hat", "coat", "bag"], "조각 셋")
	eq(a.look, FIRST, "처음 값")
	for p in WalkAvatar.PARTS:
		ok(a.mats.has(p) and not a.mats[p].is_empty(), p + " 재질이 있음")
		eq(_col(a, p), Color.html(FIRST[p]), p + " 첫 빛깔")
		eq((a.mats[p][0] as Resource).resource_name, "person_" + p, p + " 재질 칸 이름은 블렌더 모형과 같음")
	# 조각마다 재질이 따로라 한 조각만 바뀜. 빠진 열쇠는 첫 값
	a.set_look({"hat": "#FF0000"})
	eq(_col(a, "hat"), Color(1, 0, 0), "모자만 빨강")
	eq(_col(a, "coat"), Color.html(FIRST.coat), "옷은 첫 빛깔")
	var sleeve := a.get_node("Body/ArmL/Sleeve") as MeshInstance3D
	eq(sleeve.material_override, a.mats.coat[0], "소매는 옷 재질")
	a.set_look({"coat": "#336699", "bag": "", "hat": "빨강"})
	eq(_col(a, "coat"), Color.html("336699"), "#RRGGBB 를 입힘")
	eq(_col(a, "bag"), Color.html(FIRST.bag), "빈 값은 첫 빛깔")
	eq(_col(a, "hat"), Color.html(FIRST.hat), "못 읽는 값은 첫 빛깔")
	eq(a.look, {"hat": FIRST.hat, "coat": "#336699", "bag": FIRST.bag}, "입힌 값은 약속의 꼴")
	eq(a.hat_shapes(), ["hat"], "임시 모형의 모자는 하나")
	ok((a.get_node("Body/hat") as Node3D).visible, "모자가 보임")
	a.free()
	return true


func test_저장_꼴() -> bool:
	eq(Store.LOOK_FIRST, {"hat": "#DBCCA8", "coat": "#6B8566", "bag": "#8C5C3D"}, "첫 값(팀 카드의 약속)")
	eq(Store.fill_look({}), FIRST, "빈 것은 첫 값")
	eq(Store.fill_look(null), FIRST, "값이 없으면 첫 값")
	eq(Store.fill_look("ff0000"), FIRST, "꼴이 다르면 첫 값")
	var s := Store.fill_look({"hat": "#ff0000", "coat": "00FF00", "bag": "", "shoe": "#0000FF"})
	eq(s, {"hat": "#FF0000", "coat": "#00FF00", "bag": FIRST.bag}, "#RRGGBB(대문자)로, 빈 값은 첫 값, 모르는 열쇠는 뺌")
	eq(Store.fill_look({"hat": 3, "coat": null, "bag": Color(1, 0, 0)}), {"hat": FIRST.hat, "coat": FIRST.coat, "bag": "#FF0000"}, "못 읽는 값은 첫 값, Color 도 받음")
	return true


func test_꾸미기를_판에_저장하고_입힘() -> bool:
	var w: WalkMode = await _rig()
	ok(not Game.state.has(Store.LOOK_KEY), "새 판에는 꾸미기 값이 없음")
	eq(w.get_look(), FIRST, "값이 없으면 첫 값")
	var a := w.third_rig.avatar
	var pick := {"hat": "#3355EE", "coat": "#6B8566", "bag": "#E03030"}
	w.set_look(pick)
	eq(Game.state.avatar, pick, "판에 받은 꼴 그대로 저장")
	eq(w.get_look(), pick, "get_look 이 같은 값")
	ok(_same(_col(a, "hat"), Color.html("3355EE")), "곧바로 모형에 입힘")
	w.set_look({"coat": "#111111"})
	eq(Game.state.avatar, {"hat": FIRST.hat, "coat": "#111111", "bag": FIRST.bag}, "빠진 열쇠는 첫 값")
	# 1인칭이어도 저장하고, 3인칭으로 돌아오면 입음
	w.set_third("")
	w.set_look({"hat": "#008000", "coat": "#111111", "bag": "#222222"})
	w.set_third("mid")
	ok(_same(_col(w.third_rig.avatar, "hat"), Color.html("008000")), "1인칭에서 고른 것을 3인칭에서 입음")
	# 저장 글에 들어가고 다시 읽으면 그대로
	var text := Game.store.export_text()
	ok(text.contains("\"#008000\""), "저장 글에 #RRGGBB 로")
	var st := Store.new(Game.content)
	st.disabled = true
	ok(st.import_text(text), "꾸미기가 든 저장을 읽음")
	eq(st.S.avatar, Game.state.avatar, "다시 읽어도 그대로")
	eq(st.avatar_look(), Game.state.avatar, "Store.avatar_look")
	w.reset_look()
	ok(not Game.state.has(Store.LOOK_KEY), "되돌리면 값을 지움")
	eq(_col(w.third_rig.avatar, "hat"), Color.html(FIRST.hat), "첫 빛깔로")
	# 새 판이면 지워짐
	w.set_look(pick)
	Game.new_game("", "")
	ok(not Game.state.has(Store.LOOK_KEY), "새 판에는 꾸미기 값이 없음")
	_done(w)
	return true


## 꾸미기 창(ui/dialogs/look/look.gd, UiLook)과의 약속: open_with(look) 에 get_look() 을 주고, picked(look) 를 set_look 에 이음.
## 창은 팀원이 만들므로 같은 신호를 가진 대역으로 봄
class _FakeLook:
	extends RefCounted
	signal picked(look: Dictionary)
	var opened := {}

	func open_with(look: Dictionary) -> void:
		opened = look.duplicate()


func test_꾸미기_창의_picked_를_받음() -> bool:
	var w: WalkMode = await _rig()
	var d := _FakeLook.new()
	d.open_with(w.get_look())
	eq(d.opened, FIRST, "창을 여는 값은 세 조각이 다 있는 첫 값")
	d.picked.connect(w.set_look)
	var v := d.opened.duplicate()
	v.coat = "#AA3366"
	d.picked.emit(v)
	eq(Game.state.avatar, v, "견본을 누르면 판에 저장")
	ok(_same(_col(w.third_rig.avatar, "coat"), Color.html("AA3366")), "모형에 입힘")
	v.hat = "#101010"
	d.picked.emit(v)
	eq(Game.state.avatar.hat, "#101010", "누를 때마다 바뀐 값 전체")
	eq(Game.state.avatar.coat, "#AA3366", "앞에 고른 것은 그대로(전체를 보내므로)")
	d.open_with(w.get_look())
	eq(d.opened, v, "다시 열면 고른 값")
	_done(w)
	return true


## 1.0 판(꾸미기 값이 없음)의 저장을 열면 그대로 이어 하고 처음 빛깔. 꾸민 뒤 저장하면 그 값만 더해짐
func test_1점0_판의_저장이_그대로_열림() -> bool:
	var w: WalkMode = await _rig()
	for fn in ["web_save.json"]:
		var text := FileAccess.get_file_as_string("res://tests/fixtures/core/" + fn)
		ok(not text.contains("\"avatar\""), fn + ": 꾸미기 값이 없는 옛 저장")
		ok(Game.store.import_text(text), fn + ": 읽힘")
		Game.continue_game()
		await frames(1)
		w.set_process(false)
		Game.set_mode(Game.MODE_TEND)
		Game.set_mode(Game.MODE_WALK)
		await frames(1)
		w.set_process(false)
		w.switch.finish()
		for i in 10:
			w.step(DT)
		ok(w.active(), fn + ": 걷는 화면이 돎")
		eq(w.get_look(), FIRST, fn + ": 첫 값")
		var before: Dictionary = Num.parse_json(Game.store.to_text())
		w.set_look({"hat": FIRST.hat, "coat": "#802060", "bag": FIRST.bag})
		var after: Dictionary = Num.parse_json(Game.store.to_text())
		eq(after.avatar, {"hat": FIRST.hat, "coat": "#802060", "bag": FIRST.bag}, fn + ": 꾸미기 값이 더해짐")
		after.erase("avatar")
		eq(Num.js_json(after), Num.js_json(before), fn + ": 다른 값은 그대로")
	_done(w)
	return true


## 지금 판(1.0)이 쓰는 저장 글을 그대로 읽어 이어 함: 꾸미기 값이 없는 것과 있는 것
func test_지금_판의_저장을_이어_함() -> bool:
	var w: WalkMode = await _rig()
	Game.state.day = 5
	var old := Game.store.to_text()
	ok(not old.contains("\"avatar\""), "꾸미지 않으면 저장 글에 꾸미기 값을 쓰지 않음(1.0 판과 같은 글)")
	var st := Store.new(Game.content)
	st.disabled = true
	ok(st.import_text(old), "읽힘")
	eq(st.to_text(), old, "다시 쓴 글이 같음")
	_done(w)
	return true


## 기기 설정 파일이 1.0 판의 것(controls/walk_first 가 없음)이면 3인칭
func test_옛_기기_설정은_3인칭() -> bool:
	if FileAccess.file_exists(TMP_CFG):
		DirAccess.remove_absolute(TMP_CFG)
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "walk_mode", "sticks")
	cfg.set_value("ui", "layout", "auto")
	cfg.save(TMP_CFG)
	var s := Settings.new(TMP_CFG)
	s.load_file()
	eq(s.walk_mode(), "sticks", "옛 값은 그대로")
	eq(s.get_value("controls/walk_first"), false, "없는 값은 기본(3인칭)")
	s.set_value("controls/walk_first", true)
	var t := Settings.new(TMP_CFG)
	t.load_file()
	eq(t.get_value("controls/walk_first"), true, "1인칭으로 바꾼 값이 남음")
	DirAccess.remove_absolute(TMP_CFG)
	return true


# ---------------------------------------------------------------- 블렌더 모형

## 블렌더 모형의 대역(약속대로): 뼈대 하나, 마디 hat, hat_2, hat_3(모두 재질 칸 person_hat), coat(person_coat.001), bag(Person_Bag),
## face(person_skin), 동작 idle, move, rest. glb 로 써서 user:// 에 둠(저장소에는 넣지 않음). 쓴 파일의 길을 돌려줌
func _write_stand_in() -> String:
	_clear_stand_in()
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	var root := Node3D.new()
	root.name = "person"
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	sk.add_bone("root")
	root.add_child(sk)
	sk.owner = root
	var hat_mat := StandardMaterial3D.new()
	hat_mat.resource_name = "person_hat"
	hat_mat.albedo_color = Color(0.5, 0.5, 0.5)
	var at_y := {"hat": 1.4, "hat_2": 1.45, "hat_3": 1.5, "coat": 0.7, "bag": 0.8, "face": 1.2}
	var slot := {"coat": "person_coat.001", "bag": "Person_Bag", "face": "person_skin"}
	for nm: String in at_y:
		var mesh := ArrayMesh.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.3, 0.2, 0.3)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
		var m := hat_mat
		if nm == "hat_3":
			m = hat_mat.duplicate()  # 같은 이름의 다른 재질(고도가 읽으며 person_hat2 처럼 숫자를 붙임)
		if slot.has(nm):
			m = StandardMaterial3D.new()
			m.resource_name = slot[nm]
			m.albedo_color = Color(0.5, 0.5, 0.5)
		mesh.surface_set_material(0, m)
		var mi := MeshInstance3D.new()
		mi.name = nm
		mi.mesh = mesh
		mi.position = Vector3(0, at_y[nm], 0)
		sk.add_child(mi)
		mi.owner = root
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for nm in ["idle", "move", "rest"]:
		var an := Animation.new()
		an.length = 1.0
		var t := an.add_track(Animation.TYPE_POSITION_3D)
		an.track_set_path(t, NodePath("Skeleton3D/coat"))
		an.position_track_insert_key(t, 0.0, Vector3(0, 0.7, 0))
		an.position_track_insert_key(t, 1.0, Vector3(0, 0.75, 0))
		lib.add_animation(nm, an)
	ap.add_animation_library("", lib)
	root.add_child(ap)
	ap.owner = root
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var path := TMP_DIR.path_join("person_stand_in.glb")
	eq(doc.append_from_scene(root, st), OK, "대역을 glb 로 바꿈")
	eq(doc.write_to_filesystem(st, path), OK, "대역 glb 를 씀")
	root.free()
	return path


func _clear_stand_in() -> void:
	if DirAccess.dir_exists_absolute(TMP_DIR):
		for f in DirAccess.get_files_at(TMP_DIR):
			DirAccess.remove_absolute(TMP_DIR.path_join(f))
		DirAccess.remove_absolute(TMP_DIR)


func _surface_mat(a: WalkAvatar, node: String) -> BaseMaterial3D:
	for mi in a.find_children(node, "MeshInstance3D", true, false):
		return (mi as MeshInstance3D).get_surface_override_material(0) as BaseMaterial3D
	return null


func test_모형_자리에_glb_가_없으면_임시_모형() -> bool:
	_clear_stand_in()
	eq(WalkAvatar.find_model(TMP_DIR), "", "폴더가 없으면 없음")
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	var f := FileAccess.open(TMP_DIR.path_join("note.txt"), FileAccess.WRITE)
	f.store_string("x")
	f.close()
	eq(WalkAvatar.find_model(TMP_DIR), "", "glb 가 아닌 파일만 있으면 없음")
	ok(WalkAvatar.load_model("") == null, "길이 없으면 장면도 없음")
	if WalkAvatar.find_model(WalkAvatar.MODEL_DIR) == "":
		var a := WalkAvatar.new()
		ok(not a.from_model, "저장소의 모형 자리(assets/person)에 glb 가 없으면 임시 모형")
		a.free()
	_clear_stand_in()
	return true


func test_블렌더_모형이_오면_재질_칸으로_빛깔() -> bool:
	var path := _write_stand_in()
	eq(WalkAvatar.find_model(TMP_DIR), path, "폴더의 glb 를 찾음")
	var ps := WalkAvatar.load_model(path)
	ok(ps != null, "대역 glb 를 읽음")
	var a := WalkAvatar.new(ps)
	ok(a.from_model, "모형을 씀")
	eq(WalkAvatar.part_name("person_coat.001"), "coat", "블렌더의 .001 은 봐 줌")
	eq(WalkAvatar.part_name("Person_Bag"), "bag", "대소문자는 봐 줌")
	eq(WalkAvatar.part_name("person_coat_001"), "coat", "고도가 바꾼 _001 도 봐 줌")
	eq(WalkAvatar.part_name("person_hat2"), "hat", "겹친 이름에 붙은 숫자도 봐 줌")
	eq(WalkAvatar.part_name("person_hats"), "", "다른 이름")
	eq(WalkAvatar.part_name("hat"), "", "조각 이름만으로는 재질 칸이 아님")
	eq(WalkAvatar.part_name("person_skin"), "", "빛깔을 고르지 않는 칸")
	eq(a.mats.hat.size(), 3, "모자 꼴 셋이 모두 person_hat 칸")
	ok(a.mats.has("coat") and a.mats.has("bag"), "옷과 가방 칸을 찾음")
	for p in WalkAvatar.PARTS:
		eq(_col(a, p), Color.html(FIRST[p]), p + " 처음에는 첫 값")
	# 모자 꼴: 처음에는 hat 만 보임
	eq(a.hat_shapes(), ["hat", "hat_2", "hat_3"], "모자 꼴 셋")
	eq(WalkAvatar.hat_id("hat_2_001"), "hat_2", "고도가 바꾼 이름도 봐 줌")
	eq(WalkAvatar.hat_id("hatband"), "", "모자가 아님")
	var vis := func(nm: String) -> bool: return (a.find_children(nm, "MeshInstance3D", true, false)[0] as Node3D).visible
	ok(vis.call("hat") and not vis.call("hat_2") and not vis.call("hat_3"), "처음에는 hat 만 보임")
	a.show_hat("hat_3")
	ok(not vis.call("hat") and vis.call("hat_3"), "다른 꼴로 바꿀 수 있음")
	a.show_hat("hat_9")
	eq(a.hat, "hat_3", "없는 꼴이면 그대로")
	# 빛깔
	a.set_look({"hat": "#FF0000", "coat": "#00FF00", "bag": ""})
	eq(_surface_mat(a, "hat").albedo_color, Color(1, 0, 0), "모자 표면")
	eq(_surface_mat(a, "hat_2").albedo_color, Color(1, 0, 0), "다른 꼴의 모자도 같은 빛깔")
	eq(_surface_mat(a, "coat").albedo_color, Color(0, 1, 0), "옷 표면")
	ok(_same(_surface_mat(a, "bag").albedo_color, Color.html(FIRST.bag)), "빈 값은 첫 빛깔")
	ok(_surface_mat(a, "face") == null, "살갗은 손대지 않음")
	var src := a.find_children("coat", "MeshInstance3D", true, false)[0] as MeshInstance3D
	ok(src.mesh.surface_get_material(0) != _surface_mat(a, "coat"), "모형 파일의 재질은 바꾸지 않음(따로 둠)")
	a.free()
	_clear_stand_in()
	return true


func test_블렌더_모형의_동작을_틂() -> bool:
	var w: WalkMode = await _rig()
	var a := WalkAvatar.new(WalkAvatar.load_model(_write_stand_in()))
	a.top_level = true
	w.add_child(a)
	a.step(w, Vector3.ZERO, DT)
	eq(a.anim_name(), "idle", "서 있으면 idle")
	w.moving = true
	w.move_dir = Vector2(0, -1)
	a.step(w, Vector3.ZERO, DT)
	eq(a.anim_name(), "move", "걸으면 move")
	var walk_k := a._anim.speed_scale
	w.fast = true
	a.step(w, Vector3.ZERO, DT)
	eq(a.pose, "run", "뜀")
	eq(a.anim_name(), "move", "뛰어도 move")
	ok(a._anim.speed_scale > walk_k * 1.3, "뛰면 move 를 빠르게 틂")
	w.moving = false
	w.fast = false
	w.sit_k = 1.0
	a.step(w, Vector3.ZERO, DT)
	eq(a.pose, "sit", "앉음")
	eq(a.anim_name(), "rest", "앉으면 rest")
	w.sit_k = 0.0
	w.remove_child(a)
	a.free()
	_clear_stand_in()
	_done(w)
	return true


## 스위치(WalkAvatar.USE_KEEPER)는 꺼 둠: 기본은 임시 모형이고 glb 를 읽지 않음. 켜면 걷는 화면이 지킴이 모형을 씀
func test_지킴이_모형은_꺼_두고_켜면_나옴() -> bool:
	ok(not WalkAvatar.USE_KEEPER and not WalkAvatar.keeper, "꺼 둠(민영이 고쳐 온 뒤에 켬)")
	var path := WalkAvatar.find_model(WalkAvatar.MODEL_DIR)
	ok(path != "", "glb 는 저장소에 있음")
	WalkAvatar.loaded = ""
	var w: WalkMode = await _rig()
	ok(not w.third_rig.avatar.from_model, "걷는 화면은 임시 모형")
	eq(WalkAvatar.loaded, "", "꺼 둔 동안 glb 를 읽지 않음")
	_done(w)
	WalkAvatar.keeper = true
	var w2: WalkMode = await _rig()
	WalkAvatar.keeper = false
	var a := w2.third_rig.avatar
	ok(a.from_model, "켜면 지킴이 모형")
	eq(WalkAvatar.loaded, path, "켜면 glb 를 읽음")
	for i in 10:
		w2.step(DT)
	ok(not w2.moving, "아무것도 누르지 않으면 가만히 섬")
	eq(a.anim_name(), "idle", "걷는 화면에서 동작이 돎")
	w2.set_look({"hat": "#3355EE"})
	ok(_same(_col(a, "hat"), Color.html("3355EE")), "꾸민 빛깔도 입음")
	_done(w2)
	return true


## 저장소의 지킴이 모형(assets/person, GD-68). 스위치를 켜고 봄: 약속한 조각과 동작이 있고, 서고 걷고 앉을 때 발이나 몸이 땅에 닿음
func test_저장소의_지킴이_모형() -> bool:
	if WalkAvatar.find_model(WalkAvatar.MODEL_DIR) == "":
		return true
	var w: WalkMode = await _rig()
	WalkAvatar.keeper = true
	var a := WalkAvatar.new()
	WalkAvatar.keeper = false
	a.top_level = true
	w.add_child(a)
	ok(a.from_model, "glb 를 씀")
	for p in WalkAvatar.PARTS:
		ok(a.mats.has(p), p + " 재질 칸")
	a.set_look({"coat": "#336699"})
	eq(_col(a, "coat"), Color.html("336699"), "옷만 바뀜")
	ok(_same(_col(a, "hat"), Color.html(FIRST.hat)), "모자는 그대로")
	var sk := a.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var pts := WalkAvatar._bone_points(sk)
	for c in [["idle", false, 0.0], ["move", true, 0.0], ["rest", false, 1.0]]:
		w.moving = c[1]
		w.move_dir = Vector2(0, -1) if c[1] else Vector2.ZERO
		w.sit_k = c[2]
		for i in 60:
			a.step(w, Vector3.ZERO, DT)
		eq(a.anim_name(), c[0], "동작 " + c[0])
		a._anim.play(c[0], 0.0)
		a._anim.advance(0.5)
		var worst := 0.0
		for i in 10:
			a._anim.seek(a._anim.current_animation_length * i / 10.0, true)
			a.step(w, Vector3.ZERO, 0.0)
			a._root.rotation = Vector3.ZERO  # 걷기의 기울기는 빼고 봄
			var low := INF
			for b: int in pts:
				var x := a.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_pose(b)
				for q: Vector3 in pts[b]:
					low = minf(low, (x * q).y)
			worst = maxf(worst, absf(low))
		ok(worst < 0.01, "%s: 가장 낮은 곳이 땅에서 1cm 안(%.3f)" % [c[0], worst])
	w.moving = false
	w.sit_k = 0.0
	w.remove_child(a)
	a.free()
	_done(w)
	return true


## 걷는 몸이 읽는 값만 가진 대역으로 지킴이 모형을 곧게 sec 초 걷게 함. each 를 장면마다 부름
func _march(a: WalkAvatar, k: UiOpening.Walker, sp: float, sec: float, each: Callable) -> void:
	var dt := 1.0 / 60.0
	var z := 0.0
	for i in int(sec / dt):
		k.bob += dt * (11.0 if k.fast else 7.0)
		z -= sp * dt
		a.step(k, Vector3(0, 0, z), dt, 0.0)
		each.call(i)


## 지킴이 모형(GD-68): 걷고 뛸 때 디딘 발이 땅에 멎어 있고(미끄러지지 않음), 걸을 때는 늘 한 발이 땅에 닿음. 발이 닿는 때가 발소리(bob 이 반 바퀴를 넘는 때)와 맞음
func test_지킴이의_디딘_발이_미끄러지지_않음() -> bool:
	for c in [["walk", 2.16, 0.40], ["run", 4.59, 0.52], ["walk", 1.51, 0.40]]:
		var a := WalkAvatar.new(load(WalkAvatar.find_model(WalkAvatar.MODEL_DIR)) as PackedScene)
		add_node(a)
		var sk := a.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var pts := WalkAvatar._bone_points(sk)
		var k := UiOpening.Walker.new()
		k.moving = true
		k.move_dir = Vector2(0, -1)
		k.fast = c[0] == "run"
		var m := {"prev": {}, "slip": 0.0, "still": 0, "n": 0, "lo": INF, "hi": -INF}
		_march(a, k, c[1], 3.0, func(i: int) -> void:
			var now := {}
			for nm in ["foot.L", "foot.R"]:
				var b := sk.find_bone(nm)
				var x := sk.global_transform * sk.get_bone_global_pose(b)
				now[nm] = x * (pts[b] as PackedVector3Array)
			if i >= 90:
				# 앞 장면에서 가장 낮던 점이 이 장면까지 움직인 거리
				var f := ""
				var j := 0
				var y := INF
				for nm: String in m.prev:
					for q in m.prev[nm].size():
						if m.prev[nm][q].y < y:
							y = m.prev[nm][q].y
							f = nm
							j = q
				var d: Vector3 = now[f][j] - m.prev[f][j]
				var h := Vector2(d.x, d.z).length()
				m.slip += h
				m.n += 1
				m.lo = minf(m.lo, y)
				m.hi = maxf(m.hi, y)
				if h < 0.15 * float(c[1]) / 60.0:
					m.still += 1
			m.prev = now)
		var per: float = m.slip / (float(c[1]) * m.n / 60.0)
		ok(per < c[2], "%s %.2fm/s: 나아간 1m 마다 미끄러짐 %.2fm" % [c[0], c[1], per])
		ok(m.still > m.n * 0.45, "%s: 발이 멎은 때 %d%%" % [c[0], 100 * m.still / m.n])
		ok(m.lo > -0.01, "%s: 땅에 파묻히지 않음(%.3f)" % [c[0], m.lo])
		if c[0] == "walk":
			ok(m.hi < 0.01, "늘 한 발이 땅에 닿음(%.3f)" % m.hi)
		if c[1] > 2.0:
			var off := wrapf(k.bob / TAU - a._anim.current_animation_position / a._anim.current_animation_length, -0.5, 0.5)
			ok(absf(off) < 0.05, "%s: 발소리와 때가 맞음(%.3f)" % [c[0], off])
		a.queue_free()
	return true


## 쌍안경, 사진기를 들면 지킴이도 두 손을 얼굴로 올리고, 내리면 되돌아옴
func test_지킴이가_쌍안경을_들면_팔을_올림() -> bool:
	var a := WalkAvatar.new(load(WalkAvatar.find_model(WalkAvatar.MODEL_DIR)) as PackedScene)
	add_node(a)
	var sk := a.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var k := UiOpening.Walker.new()
	var wrist := func(nm: String) -> float:
		return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(nm)) * Vector3(0, 0.215, 0)).y
	for fp: float in [0.0, 0.4, 1.0, 0.0]:
		a.step(k, Vector3.ZERO, DT, fp)
		for nm in ["forearm.L", "forearm.R"]:
			var y: float = wrist.call(nm)
			if fp > 0.0:
				ok(y > 1.15, "%s: 든 정도 %.1f 에 손이 얼굴 높이(%.2f)" % [nm, fp, y])
			else:
				ok(y < 0.8, "%s: 내리면 손이 아래(%.2f)" % [nm, y])
	ok(a.can_work(), "허리를 숙여 일하는 동작이 있음(오프닝)")
	a.queue_free()
	return true
