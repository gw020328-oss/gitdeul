extends TestCase
## 글꼴(G7): 테마가 글꼴 파일 셋을 쓰고, 화면에 나올 수 있는 모든 글자가 글꼴에 있는지(빠지면 네모로 보임).
## 글을 모으는 곳: 스크립트의 따옴표 안 글(ui, modes, actors, core, world, input, audio), 이 판의 내용 자료
## (구역, 이웃의 이름과 학명과 이야기, 소식, 낱말, 때의 이름), 만든 사람과 출처(credits.json, 글꼴 라이선스 전문, 고도 알림).
## 줄인 글꼴(고운바탕, 고운돋움)은 모든 글자를 스스로 가져야 함. 원본 그대로인 나눔손글씨 펜은 없는 글자가 본문 글꼴로 넘어가므로 본문에 있으면 됨.

const DIRS := ["res://ui", "res://modes", "res://actors", "res://core", "res://world", "res://input", "res://audio"]

var _chars := {}


func _add(t: String) -> void:
	for i in t.length():
		var c := t.unicode_at(i)
		if c <= 32 or c == 0x7f or (c >= 0x80 and c < 0xa0) or c == 0xfeff:
			continue
		_chars[c] = true


func _walk(v: Variant) -> void:
	if v is Dictionary:
		for k in v:
			var ks := str(k)
			if ks.ends_with("From") or ks.ends_with("Sources") or ks.ends_with("CheckedOn") or ks in ["from", "when", "sources"]:
				continue
			_walk(v[k])
	elif v is Array:
		for x in v:
			_walk(x)
	elif v is String:
		_add(v)


func _gd_files(dir: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		_gd_files(dir.path_join(sub), out)


func _collect() -> void:
	var game: Node = tree.root.get_node("Game")
	# 스크립트의 글(주석은 뺌)
	var files := []
	for d in DIRS:
		_gd_files(d, files)
	var re := RegEx.new()
	re.compile("\"((?:[^\"\\\\\\n]|\\\\.)*)\"")
	for f in files:
		for line in FileAccess.get_file_as_string(f).split("\n"):
			var code: String = line
			var hash := code.find("#")
			if hash >= 0 and not code.substr(0, hash).contains("\""):
				code = code.substr(0, hash)
			for mt in re.search_all(code):
				_add(mt.get_string(1).replace("\\n", " ").replace("\\\"", "\""))
	# 이 판의 내용
	for z in game.visible_zones():
		for key in ["name", "season", "dilemma", "aiSays", "hardReason", "title", "keeper", "tiles", "items", "earn", "intruder"]:
			_walk(z.get(key))
	for sp in game.visible_species():
		_walk(sp)
	for it in game.content.intruder.values():
		_walk(it)
	var news = JSON.parse_string(FileAccess.get_file_as_string("res://data/content/news.json"))
	for n in news.news:
		_walk(n.get("text", ""))
	_walk(Cfg.read_json(IntruderLand.PATH))
	_walk(game.content.words)
	for p in game.cfg.phases:
		_add(str(p.name))
	_walk(game.release.about)
	_walk(game.release.ending_title)
	_walk(game.release.ending_text)
	# 출처 화면
	_walk(UiCredits.data())
	var ofl = JSON.parse_string(FileAccess.get_file_as_string("res://assets/fonts/ofl.json"))
	_walk(ofl)
	_add(Engine.get_license_text())
	for c in Engine.get_copyright_info():
		_add(str(c.get("name", "")))
	# 숫자와 기호는 늘 쓰임
	_add("0123456789+-/·,.:()'%")


func test_테마가_글꼴_파일_셋을_씀() -> bool:
	for w in ["body", "title", "note"]:
		ok(NotebookTheme.is_file_font(w), w + ": 글꼴 파일")
	var t := NotebookTheme.build(UiLayout.metrics())
	ok(t.default_font == NotebookTheme.font("body"), "기본 글꼴은 고운돋움")
	ok(t.get_font("font", "Title") == NotebookTheme.font("title"), "제목은 고운바탕")
	ok(t.get_font("font", "Note") == NotebookTheme.font("note"), "손글씨는 나눔손글씨 펜")
	ok((NotebookTheme.font("body") as FontFile).resource_path.ends_with("GowunDodum-Regular.ttf"), "본문 파일")
	ok((NotebookTheme.font("note").fallbacks as Array).size() > 0, "손글씨는 없는 글자를 본문으로 넘김")
	return true


func test_화면의_모든_글자가_글꼴에_있음() -> bool:
	_collect()
	ok(_chars.size() > 500, "모은 글자 %d자" % _chars.size())
	var body := NotebookTheme.font("body") as FontFile
	var title := NotebookTheme.font("title") as FontFile
	var note := NotebookTheme.font("note") as FontFile
	var miss_body := PackedStringArray()
	var miss_title := PackedStringArray()
	var miss_note := PackedStringArray()
	var note_fb := 0
	for c in _chars:
		var ch := String.chr(c)
		if not body.has_char(c):
			miss_body.append(ch)
		if not title.has_char(c):
			miss_title.append(ch)
		if not note.has_char(c):
			if body.has_char(c):
				note_fb += 1
			else:
				miss_note.append(ch)
	eq(miss_body.size(), 0, "고운돋움에 빠진 글자 없음 " + "".join(miss_body))
	eq(miss_title.size(), 0, "고운바탕에 빠진 글자 없음 " + "".join(miss_title))
	eq(miss_note.size(), 0, "나눔손글씨 펜에 없고 본문에도 없는 글자 없음 " + "".join(miss_note))
	ok(true, "나눔손글씨 펜에 없어 본문으로 넘어가는 글자 %d자" % note_fb)
	return true


func test_줄인_글꼴의_크기() -> bool:
	for f in ["GowunDodum-Regular.ttf", "GowunBatang-Bold.ttf"]:
		var n := FileAccess.get_file_as_bytes("res://assets/fonts/" + f).size()
		ok(n > 100000 and n < 2500000, f + ": 줄인 크기 %d바이트" % n)
	return true
