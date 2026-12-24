class_name UiCredits
extends UiSheet
## 만든 사람과 출처(출시 계획 6장). 설정에서 들어감.
## 줄은 credits.json 에서 읽음(동물 모형의 줄은 모형을 무엇으로 갈지 정해지면 그 파일만 고침).
## 담는 것: 만든 사람, 예보가 배운 기록(이 판에 든 구역마다), 이웃 이야기의 출처(열린 구역 이웃의 story.sources, badgesSources),
## 배경 음악(data/music.json 의 곡마다 이름, 만든 이, 이용 허락, 출처. 두 곳에 적지 않게 그 파일을 바로 읽음), 이웃의 울음소리(data/calls.json 의 녹음을 쓰는 종마다. CallBook.credit_lines), 동물 모형, 글꼴 셋(OFL), 고도 엔진(MIT)과 그 안의 라이브러리 알림(접음)

const DATA := "res://ui/dialogs/credits/credits.json"

var _open := {}


## credits.json 에 배경 음악의 줄(music_lines)을 "music_lines" 로 더하고, 예보가 배운 기록은 이 판에 든 구역의 줄만 남겨 돌려줌(글꼴과 판의 글 시험이 이것을 훑음)
static func data() -> Dictionary:
	var f := FileAccess.open(DATA, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return {}
	d["music_lines"] = music_lines(d)
	d["call_lines"] = CallBook.credit_lines()
	if d.get("records") is Dictionary:
		d.records["lines"] = record_lines(d.records)
		d.records.erase("zones")
		d.records.erase("all")
	return d


## 예보가 배운 기록의 줄: 이 판에 든 구역의 것만 구역 차례로, 그 뒤에 늘 나오는 줄(all)(들녘만 든 판에는 다른 구역의 이름이 나오지 않음)
static func record_lines(rec: Dictionary) -> Array:
	var out := []
	for zid in Release.ALL_ZONES:
		if Game.release.has_zone(zid):
			out.append_array(rec.get("zones", {}).get(zid, []))
	out.append_array(rec.get("all", []))
	return out


## 배경 음악의 곡마다 한 줄: "곡 이름, 만든 이. 이용 허락. 출처 주소". 값은 music.json 그대로(같은 곡은 한 번만)
static func music_lines(d: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var path := str(d.get("music", {}).get("file", ""))
	if path == "" or not FileAccess.file_exists(path):
		return out
	var j = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (j is Dictionary) or not (j.get("zones") is Dictionary):
		return out
	for zid in j.zones:
		var t = j.zones[zid]
		if not (t is Dictionary) or str(t.get("title", "")) == "":
			continue
		var line := str(t.title)
		if str(t.get("artist", "")) != "":
			line += ", " + str(t.artist)
		for k in ["license", "source"]:
			if str(t.get(k, "")) != "":
				line += ". " + str(t[k])
		if not (line in out):
			out.append(line)
	return out


func title() -> String:
	return "만든 사람과 출처"


func _fill(b: VBoxContainer) -> void:
	var d := data()
	_section(b, str(d.get("team", {}).get("title", "만든 사람")), d.get("team", {}).get("lines", []))
	_section(b, str(d.get("records", {}).get("title", "예보가 배운 기록")), d.get("records", {}).get("lines", []))
	# 이웃 이야기의 출처
	var names: Dictionary = d.get("source_names", {})
	_head(b, "이웃 이야기의 출처")
	b.add_child(UiKit.para("이웃의 실제 이야기와 표지는 아래 자료를 읽고 팀이 새로 썼어요.", "Small"))
	var src := sources(names)
	var sl := UiKit.para(" · ".join(src), "Small")
	sl.name = "StorySources"
	b.add_child(sl)
	# 배경 음악
	var ml: PackedStringArray = d.get("music_lines", PackedStringArray())
	if not ml.is_empty():
		_head(b, str(d.get("music", {}).get("title", "배경 음악")))
		for i in ml.size():
			var p := UiKit.para(ml[i], "Small")
			p.name = "Music_%d" % i
			b.add_child(p)
	# 이웃의 울음소리(녹음을 쓰는 종이 있을 때만)
	var cl: PackedStringArray = d.get("call_lines", PackedStringArray())
	if not cl.is_empty():
		_section(b, str(d.get("calls", {}).get("title", "이웃의 울음소리")), d.get("calls", {}).get("lines", []))
		for i in cl.size():
			var p := UiKit.para(cl[i], "Small")
			p.name = "Call_%d" % i
			b.add_child(p)
	# 동물 모형
	_head(b, "모형")
	for mo in d.get("models", []):
		if not bool(mo.get("on", true)):
			continue
		b.add_child(UiKit.para(model_names(mo) + ": " + str(mo.get("line", "")) + (" " + str(mo.url) if str(mo.get("url", "")) != "" else ""), "Small"))
	# 글꼴: 이름, 라이선스, 저작권 줄(OFL.txt 의 첫머리), 줄였는지. 라이선스 전문은 글꼴마다 접음
	_head(b, "글꼴")
	var ofl := {}
	var lf := str(d.get("font_license_file", ""))
	if lf != "" and FileAccess.file_exists(lf):
		var j = JSON.parse_string(FileAccess.get_file_as_string(lf))
		if j is Dictionary:
			ofl = j
	for fo in d.get("fonts", []):
		var line := str(fo.get("name", "")) + ", " + str(d.get("font_license", "SIL Open Font License 1.1"))
		if str(fo.get("note", "")) != "":
			line += ". " + str(fo.note)
		var fl := UiKit.para(line, "Small")
		fl.name = "Font_" + str(fo.get("file", "")).get_basename()
		b.add_child(fl)
		if str(fo.get("copyright", "")) != "":
			b.add_child(UiKit.para(str(fo.copyright), "Small"))
		var file := str(fo.get("file", ""))
		if ofl.has(file):
			_fold(b, "ofl_" + file.get_basename(), str(fo.get("name", "")).get_slice(" (", 0) + " 라이선스 전문", str(ofl[file]))
	# 고도 엔진
	_head(b, "엔진")
	b.add_child(UiKit.para("Godot Engine, MIT License. godotengine.org/license", "Small"))
	_fold(b, "godot", "고도 엔진과 그 안의 라이브러리 알림", _engine_notice())


## 이 판에 든 이웃(Game.visible_species)의 출처를 이름으로(같은 곳은 한 번만)
static func sources(names: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for sp in Game.visible_species():
		var lst: Array = []
		lst.append_array(sp.get("story", {}).get("sources", []))
		lst.append_array(sp.get("badgesSources", []))
		for u in lst:
			var us := str(u)
			var key := us
			if us.begins_with("http"):
				key = us.replace("https://", "").replace("http://", "").trim_prefix("www.").get_slice("/", 0)
			var nm := str(names.get(key, key))
			if not (nm in out):
				out.append(nm)
	return out


func _engine_notice() -> String:
	var t := Engine.get_license_text()
	var comps := PackedStringArray()
	for c in Engine.get_copyright_info():
		comps.append(str(c.get("name", "")))
	return t + "\n\n" + ", ".join(comps)


func _head(b: VBoxContainer, text: String) -> void:
	var l := UiKit.label(text, "Title")
	l.add_theme_font_size_override("font_size", int(m.body))
	b.add_child(l)


func _section(b: VBoxContainer, head: String, lines: Array) -> void:
	_head(b, head)
	for ln in lines:
		if str(ln) != "":
			b.add_child(UiKit.para(str(ln), "Small"))


func _fold(b: VBoxContainer, key: String, head: String, text: String) -> void:
	var btn := UiKit.button(head, "", m, "ChipOn" if _open.get(key, false) else "")
	btn.name = "Fold_" + key
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.pressed.connect(func():
		_open[key] = not _open.get(key, false)
		rebuild())
	b.add_child(btn)
	if _open.get(key, false):
		var p := UiKit.para(text, "Small")
		p.name = "FoldText_" + key
		b.add_child(p)


func buttons() -> Array:
	return [make_button("닫기", close)]


## 모형 줄의 이름. received 의 종은 이 판에 든 이웃(Game.visible_species)이고 받은 모형 파일이 들어온 것만 뒤에 붙음
static func model_names(mo: Dictionary) -> String:
	var what := str(mo.get("what", ""))
	var names := {}
	for sp in Game.visible_species():
		names[str(sp.id)] = str(sp.name)
	for id in mo.get("received", []):
		if names.has(str(id)) and ActorModels.has_rig(str(id)):
			what = what.trim_suffix(" 모형") + ", " + str(names[str(id)]) + " 모형"
	return what
