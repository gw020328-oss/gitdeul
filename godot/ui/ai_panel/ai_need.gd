class_name UiAiNeed
extends RefCounted
## 예보 창의 깃듦 조건 기호(GD-66)와, 한 겹 뒤의 글을 담는 말풍선의 몸.
## 조건 기호: 그림 하나(자료의 icon) 뒤에 칸이나 점이 need 개 줄 서고 have 개가 참. 맞으면 모두 차고 끝에 표시 하나.
##   칸을 세는 조건(mark 가 cell)은 육각 칸, 날을 세는 조건(mark 가 day)은 둥근 점.
## 글("볏짚 남긴 논 5칸 · 지금 3칸")과 근거 한 줄은 한 겹 뒤: 기호를 누르면 말풍선, PC는 올려놓아도 풀이(UiAiPanel.toggle_tip).
## 그림은 ui/theme/icons/ 의 파일 이름으로 부름(같은 이름의 그림으로 갈아 끼우면 바뀜). 조건과 글은 Sim.settle_need 가 줌

## 폰에서 길게 누른 것으로 치는 시간(가꾸는 화면의 칸 칩 UiTileIcons.LONG_SEC 와 같음)
const LONG_SEC := 0.45


## 조건 글: "볏짚 남긴 논 5칸 · 지금 3칸", 맞으면 "볏짚 남긴 논 5칸 · 됐어요"
static func line(nd: Dictionary) -> String:
	var head := str(nd.what) + " " + Num.js_str(nd.need) + str(nd.unit)
	return head + (" · 됐어요" if bool(nd.ok) else " · 지금 " + Num.js_str(nd.have) + str(nd.unit))


## 말풍선에 넣을 줄: 조건 글, 그리고 근거 한 줄(도장은 근거의 갈래)
static func tip_lines(nd: Dictionary) -> Array:
	return [{"t": "깃들려면 " + line(nd)}, {"t": str(nd.why), "stamp": str(nd.basis), "v": "Small"}]


## 글 목록을 말풍선의 줄로
static func plain_lines(texts: Array) -> Array:
	return texts.map(func(t): return {"t": str(t)})


## 조건 기호의 줄(단추). 누르면 무엇을 할지는 부른 쪽이 pressed 에 이음
static func row(nd: Dictionary, m: Dictionary) -> Button:
	var s := float(m.icon) * 0.72
	var gap := float(m.gap)
	var b := Button.new()
	b.name = "Need"
	b.theme_type_variation = "Flat"
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = "깃들려면 " + line(nd)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.set_meta("need", nd)
	var h := HBoxContainer.new()
	h.name = "Marks"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", int(gap * 0.4))
	if str(nd.icon) != "" and UiKit.tex(str(nd.icon)) != null:
		var ic := UiKit.icon(str(nd.icon), s, NotebookTheme.C.ink_2)
		ic.name = "NeedIcon"
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
	var p := Pips.new(int(nd.need), float(nd.have), str(nd.mark) == "day", bool(nd.ok), s * 0.78)
	p.name = "Pips"
	h.add_child(p)
	b.add_child(h)
	var sz := h.get_combined_minimum_size()
	b.custom_minimum_size = Vector2(sz.x + gap * 0.6, maxf(sz.y + gap * 0.5, float(m.btn) * 0.45))
	h.position = Vector2(gap * 0.3, (b.custom_minimum_size.y - sz.y) * 0.5)
	h.size = sz
	return b


## 근거 창 안의 조건 몫: 조건 글, 도장과 근거 한 줄, "방향은 연구, 숫자는 게임 값", 출처와 읽은 정도
static func basis_block(nd: Dictionary, m: Dictionary) -> Control:
	var v := UiKit.vbox(float(m.gap) * 0.25)
	v.name = "NeedBasis"
	var head := UiKit.hbox(float(m.gap) * 0.5)
	head.add_child(row_marks(nd, m))
	var hl := UiKit.para("깃들려면 " + line(nd), "")
	hl.name = "NeedLine"
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	v.add_child(head)
	var why := UiKit.hbox(float(m.gap) * 0.5)
	why.add_child(UiKit.stamp(str(nd.basis), m))
	var wl := UiKit.para(str(nd.why), "Small")
	wl.name = "NeedWhy"
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	why.add_child(wl)
	v.add_child(why)
	if str(nd.get("note", "")) != "":
		var nl := UiKit.para(str(nd.note), "Small")
		nl.name = "NeedNote"
		v.add_child(nl)
	for s in nd.get("sources", []):
		if s is Dictionary:
			var sl := UiKit.para("출처: " + str(s.get("name", "")) + " · " + str(s.get("read", "")), "Small")
			sl.name = "NeedSource"
			v.add_child(sl)
	return v


## 근거 창에서 조건 글 앞에 놓는 기호(누르지 않음)
static func row_marks(nd: Dictionary, m: Dictionary) -> Control:
	var s := float(m.icon) * 0.72
	var h := HBoxContainer.new()
	h.name = "Marks"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_theme_constant_override("separation", int(float(m.gap) * 0.4))
	if str(nd.icon) != "" and UiKit.tex(str(nd.icon)) != null:
		var ic := UiKit.icon(str(nd.icon), s, NotebookTheme.C.ink_2)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
	h.add_child(Pips.new(int(nd.need), float(nd.have), str(nd.mark) == "day", bool(nd.ok), s * 0.78))
	return h


## 말풍선의 몸: 줄마다 글(도장이 있으면 앞에). 너비 w 안에서 줄바꿈
static func tip_panel(lines: Array, m: Dictionary, w: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "Tip"
	p.theme_type_variation = "Card"
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UiKit.vbox(float(m.gap) * 0.3)
	v.name = "TipLines"
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var inner := maxf(float(m.body) * 6.0, w - float(m.pad) * 2.0)
	for d in lines:
		var l := UiKit.para(str(d.get("t", "")), str(d.get("v", "")))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if str(d.get("stamp", "")) != "":
			var h := UiKit.hbox(float(m.gap) * 0.5)
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var st := UiKit.stamp(str(d.stamp), m)
			h.add_child(st)
			l.custom_minimum_size.x = maxf(float(m.body) * 4.0, inner - st.get_combined_minimum_size().x - float(m.gap) * 0.5)
			h.add_child(l)
			v.add_child(h)
		else:
			l.custom_minimum_size.x = inner
			v.add_child(l)
	return p


## 채워지는 칸(육각)이나 날(둥근 점). 맞으면 끝에 꺾은 줄 하나
class Pips:
	extends Control
	var need := 1
	var have := 0.0
	var day := false
	var ok := false
	var s := 12.0

	func _init(n: int = 1, h: float = 0.0, is_day: bool = false, done: bool = false, sz: float = 12.0) -> void:
		need = maxi(1, n)
		have = h
		day = is_day
		ok = done
		s = sz
		custom_minimum_size = Vector2(float(need) * s + float(need - 1) * gap() + (gap() * 1.5 + s if ok else 0.0), s)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func gap() -> float:
		return s * 0.28

	## 찬 개수(화면에 보이는 만큼)
	func filled() -> int:
		return need if ok else clampi(int(floor(have)), 0, need)

	func _draw() -> void:
		var C := NotebookTheme.C
		var on: Color = C.stg_settle
		var off := Color(C.ink_2, 0.75)
		var th := maxf(1.0, s * 0.11)
		var k := filled()
		for i in need:
			var c := Vector2(s * 0.5 + float(i) * (s + gap()), size.y * 0.5)
			var r := s * 0.5 - th * 0.5
			if day:
				if i < k:
					draw_circle(c, r, on)
				else:
					draw_arc(c, r, 0.0, TAU, 24, off, th, true)
			else:
				var pts := PackedVector2Array()
				for j in 6:
					var a := PI / 6.0 + float(j) * PI / 3.0
					pts.append(c + Vector2(cos(a), sin(a)) * r)
				if i < k:
					draw_colored_polygon(pts, on)
				else:
					pts.append(pts[0])
					draw_polyline(pts, off, th, true)
		if ok:
			var x0 := float(need) * s + float(need - 1) * gap() + gap() * 1.5
			var y := size.y * 0.5
			draw_polyline(PackedVector2Array([Vector2(x0 + s * 0.08, y + s * 0.02), Vector2(x0 + s * 0.38, y + s * 0.3), Vector2(x0 + s * 0.92, y - s * 0.34)]), on, maxf(2.0, s * 0.16), true)
