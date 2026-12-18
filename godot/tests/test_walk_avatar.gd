extends TestCase
## 주인공 꾸미기의 뒤쪽(GD-0 walk-ctl, walk_avatar.gd). 사람 모형의 조각(모자, 옷, 가방)마다 빛깔, 판(Game.state.avatar)에 저장,
## 블렌더 모형(같은 이름의 재질 칸)이 오면 그것을 씀, 1.0 판의 저장과 기기 설정이 그대로 열림. 화면 없이 돎.

const DT := 1.0 / 30.0
const TMP_CFG := "user://test_walk_avatar_settings.cfg"


func _rig() -> WalkMode:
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
	ok(not a.from_model or ResourceLoader.exists(WalkAvatar.MODEL_PATH), "블렌더 모형이 없으면 임시 모형")
	eq(WalkAvatar.PARTS, ["hat", "coat", "bag"], "조각 셋")
	for p in WalkAvatar.PARTS:
		ok(a.mats.has(p) and not a.mats[p].is_empty(), p + " 재질이 있음")
		eq(_col(a, p), WalkAvatar.DEFAULT_LOOK[p], p + " 처음 빛깔")
	# 조각마다 재질이 따로라 한 조각만 바뀜
	a.set_look({"hat": Color(1, 0, 0)})
	eq(_col(a, "hat"), Color(1, 0, 0), "모자만 빨강")
	eq(_col(a, "coat"), WalkAvatar.DEFAULT_LOOK.coat, "옷은 그대로")
	var sleeve := a.get_node("Body/ArmL/Sleeve") as MeshInstance3D
	eq(sleeve.material_override, a.mats.coat[0], "소매는 옷 재질")
	a.set_look({"coat": "336699", "bag": "#ffcc00", "hat": "빨강"})
	eq(_col(a, "coat"), Color.html("336699"), "rrggbb 글도 받음")
	eq(_col(a, "bag"), Color.html("ffcc00"), "#rrggbb 도 받음")
	eq(_col(a, "hat"), WalkAvatar.DEFAULT_LOOK.hat, "못 읽는 값은 처음 빛깔")
	a.free()
	return true


func test_저장_꼴() -> bool:
	var s := WalkAvatar.look_to_save({"hat": Color(1, 0, 0), "coat": "00ff00", "shoe": Color(0, 0, 1), "bag": 3})
	eq(s, {"hat": "ff0000", "coat": "00ff00"}, "조각 -> rrggbb, 모르는 조각과 못 읽는 값은 뺌")
	eq(WalkAvatar.look_from_save(s), {"hat": Color(1, 0, 0), "coat": Color(0, 1, 0)}, "다시 Color 로")
	eq(WalkAvatar.look_from_save(null), {}, "저장에 없으면 빈 것")
	eq(WalkAvatar.look_from_save("ff0000"), {}, "꼴이 다르면 빈 것")
	return true


func test_꾸미기를_판에_저장하고_입힘() -> bool:
	var w: WalkMode = await _rig()
	ok(not Game.state.has(WalkMode.LOOK_KEY), "새 판에는 꾸미기 값이 없음")
	eq(w.get_look(), WalkAvatar.DEFAULT_LOOK, "값이 없으면 처음 빛깔")
	var a := w.third_rig.avatar
	w.set_look({"hat": Color(0.2, 0.3, 0.9), "bag": Color(0.9, 0.2, 0.2)})
	eq(Game.state.avatar, {"hat": Color(0.2, 0.3, 0.9).to_html(false), "bag": Color(0.9, 0.2, 0.2).to_html(false)}, "판에 rrggbb 로 저장")
	ok(_same(_col(a, "hat"), Color(0.2, 0.3, 0.9)), "곧바로 모형에 입힘")
	eq(_col(a, "coat"), WalkAvatar.DEFAULT_LOOK.coat, "고르지 않은 옷은 처음 빛깔")
	w.set_look({"coat": Color(0.1, 0.1, 0.1)})
	eq(Game.state.avatar.size(), 3, "더 고르면 합쳐짐")
	ok(_same(_col(a, "hat"), Color(0.2, 0.3, 0.9)), "앞에 고른 모자는 그대로")
	# 1인칭이어도 저장하고, 3인칭으로 돌아오면 입음
	w.set_third("")
	w.set_look({"hat": Color(0, 0.5, 0)})
	w.set_third("mid")
	ok(_same(_col(w.third_rig.avatar, "hat"), Color(0, 0.5, 0)), "1인칭에서 고른 것을 3인칭에서 입음")
	# 저장 글에 들어가고 다시 읽으면 그대로
	var text := Game.store.export_text()
	var st := Store.new(Game.content)
	st.disabled = true
	ok(st.import_text(text), "꾸미기가 든 저장을 읽음")
	eq(st.S.avatar, Game.state.avatar, "다시 읽어도 그대로")
	w.reset_look()
	ok(not Game.state.has(WalkMode.LOOK_KEY), "되돌리면 값을 지움")
	eq(_col(w.third_rig.avatar, "hat"), WalkAvatar.DEFAULT_LOOK.hat, "처음 빛깔로")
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
		eq(w.get_look(), WalkAvatar.DEFAULT_LOOK, fn + ": 처음 빛깔")
		var before: Dictionary = Num.parse_json(Game.store.to_text())
		w.set_look({"coat": Color(0.5, 0.2, 0.6)})
		var after: Dictionary = Num.parse_json(Game.store.to_text())
		eq(after.avatar, {"coat": Color(0.5, 0.2, 0.6).to_html(false)}, fn + ": 꾸미기 값이 더해짐")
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

## 블렌더 모형 흉내: 표면 넷(재질 칸 Hat, coat.001, bag, skin)과 동작 idle, walk
func _fake_model() -> PackedScene:
	var root := Node3D.new()
	root.name = "person"
	var mesh := ArrayMesh.new()
	var box := BoxMesh.new()
	for nm in ["Hat", "coat.001", "bag", "skin"]:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
		var m := StandardMaterial3D.new()
		m.resource_name = nm
		m.albedo_color = Color(0.5, 0.5, 0.5)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for nm in ["idle", "walk"]:
		var an := Animation.new()
		an.length = 1.0
		lib.add_animation(nm, an)
	ap.add_animation_library("", lib)
	root.add_child(ap)
	ap.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


func test_블렌더_모형이_오면_재질_칸으로_빛깔() -> bool:
	var ps := _fake_model()
	var a := WalkAvatar.new(ps)
	ok(a.from_model, "모형을 씀")
	eq(WalkAvatar.part_name("coat.001"), "coat", "블렌더의 .001 은 봐 줌")
	eq(WalkAvatar.part_name("Hat"), "hat", "대소문자는 봐 줌")
	eq(WalkAvatar.part_name("cape"), "", "모르는 이름")
	for p in WalkAvatar.PARTS:
		ok(a.mats.has(p), p + " 재질 칸을 찾음")
	eq(_col(a, "hat"), Color(0.5, 0.5, 0.5), "값이 없으면 모형의 빛깔")
	a.set_look({"hat": Color(1, 0, 0), "coat": Color(0, 1, 0)})
	var mi := a.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	eq((mi.get_surface_override_material(0) as BaseMaterial3D).albedo_color, Color(1, 0, 0), "모자 표면")
	eq((mi.get_surface_override_material(1) as BaseMaterial3D).albedo_color, Color(0, 1, 0), "옷 표면")
	eq((mi.get_surface_override_material(2) as BaseMaterial3D).albedo_color, Color(0.5, 0.5, 0.5), "가방은 그대로")
	ok(mi.get_surface_override_material(3) == null, "살갗은 손대지 않음")
	eq((mi.mesh.surface_get_material(0) as BaseMaterial3D).albedo_color, Color(0.5, 0.5, 0.5), "모형 파일의 재질은 바꾸지 않음(따로 둠)")
	a.free()
	return true


func test_블렌더_모형의_동작을_틂() -> bool:
	var w: WalkMode = await _rig()
	var a := WalkAvatar.new(_fake_model())
	a.top_level = true
	w.add_child(a)
	var ap := a.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	a.step(w, Vector3.ZERO, DT)
	eq(String(ap.current_animation), "idle", "서 있으면 idle")
	w.moving = true
	w.move_dir = Vector2(0, -1)
	a.step(w, Vector3.ZERO, DT)
	eq(String(ap.current_animation), "walk", "걸으면 walk")
	w.fast = true
	a.step(w, Vector3.ZERO, DT)
	eq(a.pose, "run", "뜀")
	eq(String(ap.current_animation), "walk", "run 이 없으면 walk 그대로")
	w.moving = false
	w.fast = false
	w.remove_child(a)
	a.free()
	_done(w)
	return true
