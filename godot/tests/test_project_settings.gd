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
	eq(s.get_value("graphics/fps"), 30, "초당 장면 수 기본")
	eq(s.get_value("ui/layout"), "auto", "배치 기본(폰이면 phone, 아니면 pc)")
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
