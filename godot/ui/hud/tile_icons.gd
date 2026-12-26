class_name UiTileIcons
extends RefCounted
## "글 줄인 화면" 초안(GD-46, 글자를 줄이고 아이콘으로). 칸 고르는 칩 아래에 아이콘 한 줄을 붙임.
##   좋아하는 이웃(종류 기호, 넷까지, 넘치면 +n)과 위 세모, 꺼리는 이웃과 아래 세모, 돈 되는 칸이면 동전. 드는 돈은 칩의 숫자 그대로.
##   글은 없애지 않고 한 겹 뒤로: PC는 올려놓으면, 폰은 길게 누르면 그 땅의 문장(goodFor)이 말풍선으로 나옴.
## 자료는 species.json의 likes, dislikes와 zones.json의 tile(money, goodFor)을 그대로 읽음. 칸 기호(Mark)와 이웃 종류 기호는 민영의 그림(GD-68).
## 뜻 표: 작업_설명서/글자_줄이기_아이콘_뜻.md

const MAX := 4
const LONG_SEC := 0.45
## 이웃 종류마다의 기호(ui/theme/icons). 조개(kind_shell)는 자료에 조개인 이웃이 없어 잇지 않음
const KIND_ICON := {"bird": "bird", "fish": "kind_fish", "mammal": "kind_mammal", "crab": "kind_crab", "plant": "kind_plant"}
const C_UP := Color("4f7a45")
const C_DOWN := Color("9a3b2c")


## 이 땅을 좋아하는(likes) 이웃과 꺼리는(dislikes) 이웃. stub은 뺌
static func neighbours(zid: String, tile_id: String) -> Dictionary:
	var up: Array = []
	var down: Array = []
	for sp in Game.content.zone(zid).species:
		if Num.truthy(sp.get("stub")):
			continue
		for l in sp.get("likes", []):
			if l is Dictionary and str(l.get("tile", "")) == tile_id:
				up.append(sp)
				break
		for l in sp.get("dislikes", []):
			if l is Dictionary and str(l.get("tile", "")) == tile_id:
				down.append(sp)
				break
	return {"up": up, "down": down}


## 칩(단추) 아래에 아이콘 한 줄을 붙이고, 풀이를 문장 하나(goodFor)로 바꾸고, 길게 누르기 말풍선을 닮
static func decorate(b: Button, zid: String, tile_id: String, m: Dictionary, host: Control) -> void:
	var t: Dictionary = Game.content.zone(zid).tile.get(tile_id, {})
	var nb := neighbours(zid, tile_id)
	var ic := float(m.icon) * 0.5
	var row := HBoxContainer.new()
	row.name = "Icons"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(float(m.gap) * 0.15))
	_group(row, nb.up, ic, true)
	if not nb.up.is_empty() and not nb.down.is_empty():
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(float(m.gap) * 0.5, 1)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap)
	_group(row, nb.down, ic, false)
	if Num.truthy(t.get("money")):
		var c := _tex("coin", ic, NotebookTheme.C.coin)
		c.name = "Coin"
		row.add_child(c)
	b.add_child(row)
	var rh := ic + float(m.gap) * 0.3
	# 글(이름과 값)은 위쪽 단추 높이 안에 두고, 아래에 아이콘 줄 자리를 냄
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var sb := b.get_theme_stylebox(st)
		if sb != null:
			sb = sb.duplicate()
			sb.content_margin_bottom += rh
			b.add_theme_stylebox_override(st, sb)
	b.custom_minimum_size.y = float(m.btn) + rh
	var rw := row.get_combined_minimum_size().x
	# 아이콘 줄이 이름과 값보다 넓으면 칩만 넓히고, 남는 너비는 오른쪽 여백으로 둠.
	# 그냥 넓히면 동전(단추의 오른쪽 기호)이 칩 끝에 붙어 숫자와 벌어짐(폰 바닷가의 "펄 3")
	var need := maxf(b.custom_minimum_size.x, rw + float(m.gap) * 1.6)
	var spare := need - b.get_minimum_size().x
	if spare > 0.0:
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			if b.has_theme_stylebox_override(st):
				b.get_theme_stylebox(st).content_margin_right += spare
	b.custom_minimum_size.x = need
	row.position = Vector2(float(m.gap) * 0.8, float(m.btn) - float(m.gap) * 0.15)
	row.size = Vector2(rw, ic)
	b.set_meta("compact", true)
	b.set_meta("up", nb.up.map(func(s): return str(s.id)))
	b.set_meta("down", nb.down.map(func(s): return str(s.id)))
	# 문장 하나: 올려놓으면(PC 풀이) 또는 길게 누르면(폰 말풍선)
	var line := str(t.get("goodFor", "")).trim_suffix(".")
	line = (str(t.get("name", "")) + ": " + line + ".") if line != "" else str(t.get("name", ""))
	# 돈이 모자란 칩(UiToolBar._chip의 meta "poor")은 풀이 끝줄의 까닭("… 모자라요")을 남김
	var poor := ""
	if b.has_meta("poor"):
		poor = "\n" + b.tooltip_text.get_slice("\n", b.tooltip_text.get_slice_count("\n") - 1)
	b.tooltip_text = line + poor
	b.set_meta("line", line)
	# 길게 누르기 타이머는 칩의 자식 Timer로 둠: 0.5초 안에 칩이나 화면이 지워지면 타이머도 함께 지워져
	# 지워진 칩과 도구 줄을 붙잡은 채 불리지 않음(SceneTreeTimer는 남아서 "Lambda capture ... was freed" 오류 줄을 냄)
	b.button_down.connect(func():
		b.set_meta("long", false)
		var tm := Timer.new()
		tm.one_shot = true
		tm.wait_time = LONG_SEC
		b.add_child(tm)
		tm.timeout.connect(func():
			tm.queue_free()
			if b.button_pressed:
				b.set_meta("long", true)
				show_balloon(b, line, m, host))
		tm.start())
	b.button_up.connect(func(): hide_balloon(host))


## 같은 쪽 이웃 넷까지와 +n, 그리고 세모
static func _group(row: HBoxContainer, list: Array, ic: float, up: bool) -> void:
	if list.is_empty():
		return
	for i in mini(list.size(), MAX):
		var sp: Dictionary = list[i]
		var r := _tex(str(KIND_ICON.get(str(sp.get("kind", "")), "feather")), ic, NotebookTheme.C.ink)
		r.name = ("Up_" if up else "Down_") + str(sp.id)
		r.tooltip_text = str(sp.name)
		row.add_child(r)
	if list.size() > MAX:
		var more := Label.new()
		more.text = "+" + str(list.size() - MAX)
		more.theme_type_variation = "Small"
		more.mouse_filter = Control.MOUSE_FILTER_IGNORE
		more.name = "More_" + ("up" if up else "down")
		row.add_child(more)
	var tri := Tri.new(up, ic * 0.7)
	tri.name = "TriUp" if up else "TriDown"
	row.add_child(tri)


static func _tex(name: String, s: float, c: Color) -> TextureRect:
	var r := TextureRect.new()
	r.texture = UiKit.tex(name)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(s, s)
	r.modulate = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## 말풍선: 칩 위에 문장 하나
static func show_balloon(b: Control, text: String, m: Dictionary, host: Control) -> void:
	hide_balloon(host)
	var p := PanelContainer.new()
	p.name = "Balloon"
	p.theme_type_variation = "Card"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "Small"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = float(m.get("btn", 64)) * 5.0
	p.add_child(l)
	host.get_parent().add_child(p)
	p.reset_size()
	p.size = p.get_combined_minimum_size()
	var r := b.get_global_rect()
	var vp := host.get_viewport_rect().size
	p.position = Vector2(clampf(r.get_center().x - p.size.x * 0.5, 8.0, maxf(8.0, vp.x - p.size.x - 8.0)), r.position.y - p.size.y - float(m.get("gap", 8)) * 0.5)


static func hide_balloon(host: Control) -> void:
	if host == null or host.get_parent() == null:
		return
	var old := host.get_parent().get_node_or_null("Balloon")
	if old != null:
		old.get_parent().remove_child(old)
		old.queue_free()


## 칸 기호(tile_<id>.svg)가 있는가
static func has_mark(tile_id: String) -> bool:
	return ResourceLoader.exists(UiKit.ICON_DIR + "tile_" + tile_id + ".svg")


## 칸 견본: 칸 빛깔의 물감 자국 위에 칸 기호(GD-68). 기호가 없는 칸은 UiKit.Swatch 를 그대로 씀
class Mark:
	extends UiKit.Swatch
	const DARK := 0.42  # 바탕이 이보다 어두우면 먹빛 기호가 묻혀서, 이만큼까지 종이빛을 섞음
	var tile := ""

	func _init(tile_id: String = "", c: Color = Color.GRAY, s: float = 24.0) -> void:
		super(c, s)
		tile = tile_id
		custom_minimum_size = Vector2(s, s)

	## 기호 뒤의 빛깔
	func ground() -> Color:
		var c := color
		for i in 10:
			if c.get_luminance() >= DARK:
				break
			c = c.lerp(NotebookTheme.C.paper, 0.1)
		return c

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		var pts := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 20.0
			pts.append(c + Vector2(cos(a), sin(a)) * r * (0.98 + 0.05 * sin(a * 3.0 + 0.7) + 0.03 * cos(a * 5.0)))
		draw_colored_polygon(pts, ground())
		var s := r * 1.62
		draw_texture_rect(UiKit.tex("tile_" + tile), Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, NotebookTheme.C.ink)


## 위(좋아함) 또는 아래(꺼림) 세모
class Tri:
	extends Control
	var up := true

	func _init(is_up: bool = true, s: float = 12.0) -> void:
		up = is_up
		custom_minimum_size = Vector2(s, s)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array([Vector2(w * 0.5, 0), Vector2(w, h), Vector2(0, h)]) if up else PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w * 0.5, h)])
		draw_colored_polygon(pts, C_UP if up else C_DOWN)
