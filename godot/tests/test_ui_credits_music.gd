extends TestCase
## 만든 사람과 출처 화면의 배경 음악 절(GD-46). 곡마다 이름, 만든 이, 이용 허락, 출처 주소가 data/music.json 그대로 나옴.
## 출처 화면은 music.json 을 바로 읽으므로 두 곳이 어긋날 수 없음. 여기서는 빠진 곡이나 고쳐 쓴 값이 없는지 봄.

const MUSIC := "res://data/music.json"

var ui: GameUi
var _settings0: Variant


func _tracks() -> Array:
	var j = JSON.parse_string(FileAccess.get_file_as_string(MUSIC))
	var out: Array = []
	for zid in j.zones:
		out.append(j.zones[zid])
	return out


func test_자료의_곡마다_한_줄() -> bool:
	var lines := UiCredits.data().get("music_lines", PackedStringArray()) as PackedStringArray
	var tracks := _tracks()
	ok(tracks.size() >= 4, "곡이 넷 이상")
	eq(lines.size(), tracks.size(), "곡마다 한 줄")
	for t in tracks:
		var hit := ""
		for ln in lines:
			if ln.begins_with(str(t.title) + ", "):
				hit = ln
		ok(hit != "", "곡 이름 그대로: " + str(t.title))
		for k in ["artist", "license", "source"]:
			ok(str(t.get(k, "")) != "", str(t.title) + ": " + k + " 칸이 비지 않음")
			ok(hit.contains(str(t[k])), str(t.title) + ": " + k + " 그대로")
	return true


func test_출처_화면에_곡_줄이_보임() -> bool:
	_settings0 = ShotKit.use_temp_settings(tree)
	UiLayout.override_kind = UiLayout.PHONE
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	ui = main.get_node("UI")
	await frames(2)
	ui.credits.open()
	await frames(2)
	ok(ui.credits.visible, "출처 화면이 열림")
	var shown := PackedStringArray()
	for c in ui.credits.find_children("Music_*", "Label", true, false):
		if (c as Control).is_visible_in_tree():
			shown.append(UiKit.plain((c as Label).text))
	var all := "\n".join(shown)
	for t in _tracks():
		for k in ["title", "artist", "license", "source"]:
			ok(all.contains(str(t[k])), "화면에 " + str(t.title) + "의 " + k)
	ui.credits.close()
	await frames(2)
	UiLayout.override_kind = ""
	ShotKit.restore_settings(tree, _settings0)
	return true
