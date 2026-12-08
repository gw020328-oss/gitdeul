extends TestCase
## 설정 창 아래의 판 번호(project.godot application/config/version)가 내보내는 판 번호(export_presets.cfg application/version)와 같음.
## 판을 올릴 때 두 곳을 함께 올림. 한쪽만 올리면 여기서 걸림(12월 8일: 폰 1.0.5에 "깃들 0.1.0"이 떴음)


func test_설정_창의_판_번호가_내보내는_판과_같음() -> bool:
	var shown := str(ProjectSettings.get_setting("application/config/version", ""))
	ok(shown != "", "project.godot에 판 번호가 있음")
	var cfg := ConfigFile.new()
	eq(cfg.load("res://export_presets.cfg"), OK, "export_presets.cfg를 읽음")
	var n := 0
	for sec in cfg.get_sections():
		if not sec.ends_with(".options") or not cfg.has_section_key(sec, "application/version"):
			continue
		var name := str(cfg.get_value(sec.trim_suffix(".options"), "name", sec))
		eq(str(cfg.get_value(sec, "application/version")), shown, name + " 내보내기의 application/version과 project.godot의 config/version")
		n += 1
	ok(n >= 1, "판 번호가 든 내보내기 설정 " + str(n))
	ok(UiSettings.version_text().contains(shown), "설정 창의 줄: " + UiSettings.version_text())
	return true
