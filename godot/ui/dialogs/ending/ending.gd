class_name UiEnding
extends UiSheet
## 구역 완성의 맺음(웹 판 record 의 ev.done 창을 옮김). 어려운 발길의 이웃이 모두 깃들면 솟대가 서고 지킴이의 이름이 붙음.
## 맺은 뒤에도 계속 가꿀 수 있음("계속 가꾸기"). 첫 판은 이것이 이 판의 맺음임(G15).
## 글: 이 판의 설정(Game.release 의 ending_title, ending_text)이 채워져 있으면 그것을 먼저, 비면 웹 판의 글.
## 닫으면 Game.ending_seen(구역)으로 저장에 남겨, 다시 열어도 또 뜨지 않음(때와 "이미 봤음"은 G1 한 곳에서)

var zone_id := "field"


func _init() -> void:
	closable = false
	compact = true
	compact_w = 0.55


## 웹 판의 글. 웹 판은 늘 "을"을 붙여 "봄 냇가을"이 되므로 받침에 맞춰 을/를을 고름
func web_title() -> String:
	return Text.josa(str(Game.content.zone(zone_id).name), "을/를") + " 완성했어요"


func web_text() -> String:
	return "어려운 발길의 이웃이 모두 깃들었어요. 들머리에 솟대가 섰어요. 이제 \"" + str(Game.content.zone(zone_id).get("keeper", "")) + "\"라고 불려요."


func title() -> String:
	var t := str(Game.release.ending_title) if Game.release != null else ""
	return t if t != "" else web_title()


func text() -> String:
	var t := str(Game.release.ending_text) if Game.release != null else ""
	return t if t != "" else web_text()


func show_done(zid: String) -> void:
	zone_id = zid
	open()


func _fill(b: VBoxContainer) -> void:
	var s: Dictionary = Game.state
	var z: Dictionary = Game.content.zone(zone_id)
	var row := UiKit.hbox(float(m.gap) * 2.0)
	b.add_child(row)
	var pole := Sotdae.new()
	pole.name = "Sotdae"
	pole.custom_minimum_size = Vector2(float(m.btn) * 1.3, float(m.btn) * 2.6)
	row.add_child(pole)
	var v := UiKit.vbox(m.gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var line := UiKit.para(text(), "")
	line.name = "Line"
	v.add_child(line)
	var hard := UiKit.hbox(float(m.gap) * 0.8)
	for sp in z.get("hard", []):
		var h := UiKit.hbox(float(m.gap) * 0.3)
		h.add_child(UiKit.Stage.new(3, "done", float(m.stg)))
		h.add_child(UiKit.label(str(sp.name), ""))
		hard.add_child(h)
	v.add_child(hard)
	v.add_child(UiKit.para(Num.js_str(s.year) + "해째 " + Num.js_str(s.day) + "일째에 완성했어요. 완성은 끝이 아니에요. 해마다 이웃이 돌아오는지 지켜보게 돼요.", "Small"))


func buttons() -> Array:
	var b := make_button("계속 가꾸기", _continue, true)
	b.name = "Continue"
	return [b]


## 솟대: 장대 끝에 새 한 마리(기호를 그림)
class Sotdae:
	extends Control

	func _draw() -> void:
		var C := NotebookTheme.C
		var w := size.x
		var h := size.y
		var x := w * 0.5
		draw_line(Vector2(x, h * 0.28), Vector2(x, h), C.ink_2, maxf(2.0, w * 0.06))
		draw_line(Vector2(x - w * 0.22, h), Vector2(x + w * 0.22, h), C.line, maxf(2.0, w * 0.05))
		var s := w * 0.8
		draw_texture_rect(UiKit.tex("bird"), Rect2(x - s * 0.5, h * 0.28 - s * 0.78, s, s), false, C.stamp)


func _continue() -> void:
	Game.ending_seen(zone_id)
	close()
