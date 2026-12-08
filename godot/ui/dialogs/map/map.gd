class_name UiMap
extends UiSheet
## 지도(웹 판 UI.map). 열린 구역만 그림. 아직 안 열린 구역은 잠긴 칸으로도 그리지 않음(심사 지침, G15).
## 위: 큰 육각형 구역과 그 안의 칸, 이름을 지은 자리(붉은 점). 아래: 구역마다 한 장(어려운 발길이 몇 종 깃들었나, 이름을 지은 자리, 가기 단추).
## 열린 구역이 둘 이상이고 이 판이 지도를 둘 때만 열림(GameUi.map_available).
## 팀 열쇠(Game.team_key)를 켜면 이 판의 구역을 모두 그리고, 안 열린 구역에는 '팀 열쇠로 엶'을 작게 붙임. 가기를 누르면 열고 감.


func _init() -> void:
	wide = true


func title() -> String:
	var s: Dictionary = Game.state
	return (str(s.park) if Num.truthy(s.get("park")) else "깃들 보호구역") + " 지도"


func _fill(b: VBoxContainer) -> void:
	var ids := GameUi.map_zone_ids()
	var art := MapArt.new()
	art.name = "MapArt"
	art.ui = ui
	art.zones = ids
	art.custom_minimum_size = Vector2(0, float(m.btn) * (2.6 if ui.is_phone() else 3.6))
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_child(art)
	var row := GridContainer.new()
	row.name = "Cards"
	row.columns = mini(ids.size(), 2 if ui.is_phone() else 4)
	row.add_theme_constant_override("h_separation", int(m.gap))
	row.add_theme_constant_override("v_separation", int(m.gap))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	for zid in ids:
		row.add_child(_card(zid))
	b.add_child(UiKit.para("구역은 큰 육각형이고 서로 변을 맞대고 있어요. 그 안의 칸은 작은 육각형이에요. 붉은 점은 이름을 지은 자리예요. 날은 열린 구역 모두에서 같이 가요.", "Small"))


func _card(zid: String) -> Control:
	var s: Dictionary = Game.state
	var z: Dictionary = Game.content.zone(zid)
	var here := zid == ui.zone_id()
	var c := PanelContainer.new()
	c.name = "Zone_" + zid
	c.theme_type_variation = "Card"
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := UiKit.vbox(float(m.gap) * 0.5)
	c.add_child(v)
	var hd := UiKit.hbox(float(m.gap) * 0.5)
	v.add_child(hd)
	hd.add_child(UiKit.icon(UiKit.ZONE_ICON.get(zid, "hex"), float(m.icon), NotebookTheme.zone_color(zid)))
	var nm := UiKit.label(str(z.name) + (" · 지금 여기" if here else ""), "Title")
	nm.name = "Name"
	hd.add_child(nm)
	var hard: Array = z.get("hard", [])
	var settled := hard.filter(func(sp): return float(s.rec.get(sp.id, 0)) >= 3).size()
	var st := ("완성했어요. 솟대가 섰어요. " if Game.is_zone_done(zid) else "") + "깃든 어려운 발길 " + str(settled) + " / " + str(hard.size())
	var p := UiKit.para(st, "Small")
	p.name = "State"
	v.add_child(p)
	var names := PackedStringArray()
	for id in s.get("names", {}):
		var n: Dictionary = s.names[id]
		if str(n.get("zone", "")) == zid:
			names.append(str(n.name))
	if names.size() > 0:
		v.add_child(UiKit.para("이름을 지은 자리: " + ", ".join(names), "Small"))
	var shut := not Num.truthy(s.z.get(zid, {}).get("open"))
	if shut:
		var tk := UiKit.label("팀 열쇠로 엶", "Small", NotebookTheme.C.ink_2)
		tk.name = "TeamOpen"
		v.add_child(tk)
	if not here:
		var go := UiKit.button("이 구역으로 가기", "", m, "Primary")
		go.name = "Go"
		go.pressed.connect(func():
			close()
			if shut:
				ui.team_go(zid)
			else:
				ui.go_zone(zid))
		v.add_child(go)
	if here:
		c.add_theme_stylebox_override("panel", NotebookTheme.card(m, NotebookTheme.C.paper, NotebookTheme.C.accent))
	return c


func buttons() -> Array:
	return [make_button("닫기", close)]


func open_map() -> void:
	if not ui.map_available():
		return
	Bus.map_open.emit()
	open()


## 구역 그림(웹 판 mapSvg). 큰 육각형은 변을 맞대고 지그재그로 놓임
class MapArt:
	extends Control
	var ui: GameUi
	var zones: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var C := NotebookTheme.C
		var n := zones.size()
		if n == 0:
			return
		# 웹 판의 자리(보기 칸 670x310, 큰 반지름 100)를 이 칸에 맞게 줄임
		var sq3 := sqrt(3.0)
		var RB := 100.0
		var vw := 150.0 * (n - 1) + 2.0 * RB + 20.0
		var vh := 2.0 * RB * sq3 * 0.5 + (RB * sq3 * 0.5 if n > 1 else 0.0) + 20.0
		var k := minf(size.x / vw, size.y / vh)
		var off := Vector2((size.x - vw * k) * 0.5, (size.y - vh * k) * 0.5)
		var s: Dictionary = Game.state
		for i in n:
			var zid: String = zones[i]
			var c := off + Vector2(10.0 + RB + 150.0 * i, 10.0 + RB * sq3 * 0.5 + (RB * sq3 * 0.5 if i % 2 == 1 else 0.0)) * k
			var rb := RB * k
			var here: bool = zid == ui.zone_id()
			var pts := Hex.corners(c.x, c.y, rb, true)
			draw_colored_polygon(pts, NotebookTheme.zone_color(zid).lerp(C.paper, 0.55))
			var ring := pts.duplicate()
			ring.append(pts[0])
			draw_polyline(ring, C.accent if here else C.line, maxf(1.5, rb * (0.04 if here else 0.015)), true)
			var Z: Dictionary = s.z.get(zid, {})
			var rings := float(Z.get("rings", 3))
			var rr := rb * 0.92 / (sq3 * (rings + 0.5))
			var kk := rr / Hex.R()
			var tiles: Dictionary = Z.get("tiles", {})
			for key in tiles:
				var p: Vector2 = Hex.center_k(key) * kk + c
				draw_colored_polygon(Hex.corners(p.x, p.y, rr * 0.94, false), ui.swatch(str(tiles[key])))
			for id in s.get("names", {}):
				var nm: Dictionary = s.names[id]
				if str(nm.get("zone", "")) != zid or not nm.has("cell"):
					continue
				var q: Vector2 = Hex.center_k(str(nm.cell)) * kk + c
				draw_circle(q, maxf(3.0, rr * 0.45), Color.WHITE)
				draw_circle(q, maxf(2.0, rr * 0.32), Color("b8623e"))
