class_name UiStepGain
extends Control
## 흔적 조사 기록을 내서 발자국(길잡이에 쓰는 것, core/guide_steps.gd)을 얻는 순간(GD-46).
## 작은 발자국 하나가 날아가 쌓임. 가꾸는 화면이면 길잡이 단추(없으면 예보) 쪽, 아니면 위쪽 가꾸기 단추 쪽. 셋이 다 차면 "가득 찼어요".
## 늘 보이는 자리에는 두지 않고 이 순간에만 뜸. 움직임을 줄이면 날지 않고 쌓인 모습만

const FLY := 0.75
const HOLD := 2.0
const WAIT := 0.5      # 조사함으로 카드가 날아가는 것(UiSurveyHud)이 먼저 보이게

var ui: GameUi
var m: Dictionary
var _mg: Rect2
var info := {}
var t := 0.0


func setup(u: GameUi, metrics: Dictionary, mg: Rect2) -> void:
	ui = u
	m = metrics
	_mg = mg
	name = "StepGain"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	Bus.footprint.connect(show_gain)


func show_gain(d: Dictionary) -> void:
	if not is_inside_tree() or int(d.got) == 0 and not bool(d.full):
		return
	info = d
	t = WAIT + FLY if TendPlan.still() or int(d.got) == 0 else 0.0
	visible = true
	queue_redraw()


func _process(dt: float) -> void:
	if not visible:
		return
	t += dt
	if t >= WAIT + FLY + HOLD:
		visible = false
		return
	queue_redraw()


## 날아갈 곳(화면 점)
func target() -> Vector2:
	var c: Control = null
	if Game.mode == Game.MODE_TEND and ui.ai != null:
		c = ui.ai.find_child("PlanGo", true, false)
		if c == null or not c.is_visible_in_tree():
			c = ui.ai.tab if ui.ai.tab.visible else ui.ai.sheet
	elif ui.top != null and not ui.in_room():
		c = ui.top.mode_btn
	if c != null and c.is_visible_in_tree():
		var r := c.get_global_rect()
		return Vector2(r.get_center().x, r.position.y + minf(r.size.y, float(m.btn)) * 0.5)
	return Vector2(get_viewport_rect().size.x * 0.5, _mg.position.y + float(m.top_h) * 0.5)


## 쌓이는 종이의 자리: 날아간 곳 바로 아래, 화면 안
func strip() -> Rect2:
	var ic := float(m.icon)
	var fs := int(m.small)
	var w := ic * 1.15 * GuideSteps.top() + float(m.gap) * 2.0
	if bool(info.get("full", false)):
		w += NotebookTheme.font("body").get_string_size(FULL, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(m.gap)
	var sz := Vector2(w, ic + float(m.gap))
	var c := target()
	var vp := get_viewport_rect().size
	# 걷는 화면의 단추 아래는 소식 자리라 그 오른쪽으로 비킴
	if Game.mode != Game.MODE_TEND and ui.top.info != null and ui.top.info.is_visible_in_tree():
		c.x = ui.top.info.get_global_rect().position.x + sz.x * 0.5 + float(m.gap)
	return Rect2(Vector2(clampf(c.x - sz.x * 0.5, _mg.position.x, vp.x - _mg.size.x - sz.x), c.y + float(m.btn) * 0.6), sz)


const FULL := "가득 찼어요"


func _draw() -> void:
	if info.is_empty():
		return
	var C := NotebookTheme.C
	var ic := float(m.icon)
	var landed := t - WAIT - FLY
	var tex := UiKit.tex("track")
	var box := strip()
	var n := int(info.n)
	var a := clampf((t - WAIT * 0.6) / 0.25, 0.0, 1.0) * clampf((HOLD - landed) / 0.4, 0.0, 1.0)
	if a > 0.0:
		var pts := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y + 2.0), box.end, Vector2(box.position.x + 3.0, box.end.y)])
		draw_colored_polygon(pts, Color(C.paper_hi, 0.96 * a))
		for i in GuideSteps.top():
			var on := i < n - (1 if int(info.got) > 0 and landed < 0.0 else 0)
			var s := ic * 0.95
			if on and i == n - 1 and int(info.got) > 0 and landed < 0.3 and not TendPlan.still():
				s *= 1.0 + 0.5 * (1.0 - landed / 0.3)
			var c := box.position + Vector2(float(m.gap) + ic * 1.15 * (i + 0.5), box.size.y * 0.5)
			draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(C.accent if on else C.line, a))
		if bool(info.full) and landed >= 0.0:
			var font := NotebookTheme.font("body")
			draw_string(font, Vector2(box.position.x + float(m.gap) * 1.5 + ic * 1.15 * GuideSteps.top(), box.get_center().y + int(m.small) * 0.36), FULL, HORIZONTAL_ALIGNMENT_LEFT, -1, int(m.small), Color(C.ink_2, a))
	var k := (t - WAIT) / FLY
	if int(info.got) > 0 and k > 0.0 and k < 1.0:
		var e := k * k * (3.0 - 2.0 * k)
		var from := get_viewport_rect().size * Vector2(0.5, 0.52)
		var to := box.position + Vector2(float(m.gap) + ic * 1.15 * (n - 0.5), box.size.y * 0.5)
		var p := from.lerp(to, e) + Vector2(0, -sin(e * PI) * ic * 2.5)
		draw_circle(p, ic * 0.75, C.paper_hi)
		draw_set_transform(p, sin(k * 9.0) * 0.25)
		draw_texture_rect(tex, Rect2(-Vector2(ic, ic) * 0.5, Vector2(ic, ic)), false, C.accent)
		draw_set_transform(Vector2.ZERO)
