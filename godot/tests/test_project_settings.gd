extends TestCase
## 기기 설정(core/settings.gd). 걷는 조작을 고르는 값의 이름과 자리를 지킴.

const TMP := "user://test_settings.cfg"


func test_기본값() -> bool:
	_clear()
	var s := Settings.new(TMP)
	s.load_file()
	eq(Settings.PATH, "user://settings.cfg", "저장되는 자리")
	eq(s.get_value("controls/walk_mode"), "tap", "걷는 조작의 기본은 누른 곳으로 걷기")
	eq(s.walk_mode(), Settings.WALK_TAP, "walk_mode()")
	eq(Settings.WALK_MODES, ["tap", "sticks"], "걷는 조작의 두 값")
	eq(s.get_value("controls/walk_first"), false, "걷는 화면의 기본은 3인칭(1인칭으로 걷기는 꺼짐)")
	eq(s.get_value("graphics/fps"), 0, "초당 장면 수는 단계 값을 따름")
	eq(s.get_value("graphics/quality"), "auto", "품질 기본")
	eq(s.get_value("ui/layout"), "auto", "배치 기본(폰이면 phone, 아니면 pc)")
	eq(s.get_value("ui/scale"), 1.0, "글자와 단추 배율 기본")
	eq(s.get_value("hud/bars_folded"), false, "아래 띠는 처음에 펴짐")
	eq(s.get_value("intro/opening_seen"), false, "오프닝은 처음에 아직 안 봄")
	eq(s.get_value("dev/team_key"), false, "팀 열쇠는 처음에 꺼짐")
	return true


func test_바꾸고_다시_읽기() -> bool:
	_clear()
	var got := []
	var bus := tree.root.get_node("Bus")
	var on_change := func(k, v): got.append([k, v])
	bus.settings_changed.connect(on_change)
	var s := Settings.new(TMP)
	s.load_file()
	s.set_value("controls/walk_mode", Settings.WALK_STICKS)
	bus.settings_changed.disconnect(on_change)
	eq(got, [["controls/walk_mode", "sticks"]], "Bus.settings_changed")
	ok(FileAccess.file_exists(TMP) and not FileAccess.file_exists(TMP + ".tmp"), "파일에 씀(임시 파일은 남지 않음)")
	var t := Settings.new(TMP)
	t.load_file()
	eq(t.walk_mode(), "sticks", "다시 읽어도 막대")
	var cfg := ConfigFile.new()
	cfg.load(TMP)
	eq(cfg.get_value("controls", "walk_mode"), "sticks", "파일 안의 꼴: [controls] walk_mode")
	_clear()
	return true


func test_모르는_값이면_기본으로() -> bool:
	_clear()
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "walk_mode", "fly")
	cfg.save(TMP)
	var s := Settings.new(TMP)
	s.load_file()
	eq(s.walk_mode(), "tap", "모르는 값은 기본값")
	_clear()
	return true


func _clear() -> void:
	for p in [TMP, TMP + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func test_품질_단계() -> bool:
	eq(Quality.resolve("auto", true), "phone_mid", "폰의 처음 단계")
	eq(Quality.resolve("auto", false), "pc_mid", "PC의 처음 단계")
	eq(Quality.resolve("pc_high", true), "pc_high", "고른 단계는 그대로")
	eq(Quality.resolve("없는 이름", false), "pc_mid", "모르는 이름은 auto")
	for t in Quality.TIERS:
		for k in ["shadows", "shadow_size", "shadow_splits", "scale_3d", "msaa", "scatter", "far", "fps"]:
			ok(Quality.TIERS[t].has(k), "%s의 %s" % [t, k])
	eq(Quality.values("phone_mid")["scale_3d"], 0.75, "폰 보통의 3D 배율(설계 7장)")
	eq(Quality.values("phone_low")["shadows"], false, "폰 낮음은 그림자 없음")
	eq(Quality.values("pc_high")["shadow_size"], 4096, "PC 높음의 그림자")
	var vp := SubViewport.new()
	add_node(vp)
	Quality.apply("pc_high", vp, false)
	eq(vp.msaa_3d, Viewport.MSAA_4X, "PC 높음은 안티에일리어싱")
	Quality.apply("phone_low", vp, false)
	near(vp.scaling_3d_scale, 0.67, 1e-6, "폰 낮음의 3D 배율이 창에 씀")
	return true


func test_배치() -> bool:
	var game := tree.root.get_node("Game")
	eq(game.ui_layout(), "pc", "이 컴퓨터는 auto면 pc")
	eq(game.ui_scale(), 1.0, "배율 기본")
	return true
