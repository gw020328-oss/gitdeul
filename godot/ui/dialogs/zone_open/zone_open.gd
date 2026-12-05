class_name UiZoneOpen
extends UiSheet
## 다음 구역이 열림(웹 판 record 의 ev.open 창). 어려운 발길의 이웃이 처음 깃들면 다음 구역이 열림.
## 글은 웹 판 그대로. 손가락이면 "지도(T)" 대신 "지도에서". 이 판에 든 구역이고 자료가 있을 때만 띄움(GameUi._on_record).

var zone_id := ""
var sp_id := ""


func _init() -> void:
	closable = false
	compact = true
	compact_w = 0.5


func title() -> String:
	if zone_id == "":
		return ""
	return Text.josa(str(Game.content.zone(zone_id).name), "이/가") + " 열렸어요"


func show_open(zid: String, spid: String) -> void:
	zone_id = zid
	sp_id = spid
	open()


func _fill(b: VBoxContainer) -> void:
	var z: Dictionary = Game.content.zone(zone_id)
	var h := UiKit.hbox(float(m.gap) * 0.8)
	b.add_child(h)
	h.add_child(UiKit.icon(UiKit.ZONE_ICON.get(zone_id, "hex"), float(m.icon) * 1.6, NotebookTheme.zone_color(zone_id)))
	var sp_name: String = str(Game.content.sp[sp_id].name) if Game.content.sp.has(sp_id) else "어려운 발길의 이웃"
	var line := UiKit.para(Text.josa(sp_name, "이/가") + " 깃들었어요. 깃듦이 다음 구역을 여는 열쇠예요.", "")
	line.name = "Line"
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(line)
	var where := "지도에서 " if UiLayout.touch() else "지도(T)에서 "
	var sub := UiKit.para(where + Text.josa(str(z.name), "으로/로") + " 갈 수 있어요. 날은 모든 구역에서 같이 가요. 돈도 하나로 써요.", "Small")
	sub.name = "Sub"
	b.add_child(sub)


func buttons() -> Array:
	var keep := make_button("계속 가꾸기", close)
	keep.name = "Keep"
	var see := make_button("지도 보기", _see_map, true)
	see.name = "SeeMap"
	return [keep, see]


func _see_map() -> void:
	close()
	ui.open_map.call_deferred()
