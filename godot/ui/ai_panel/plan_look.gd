class_name UiPlanLook
extends RefCounted
## 예보 창의 "부르는 길 찾기"(GD-46)에 쓰는 글과 막대. 상태는 UiAiPanel, 짝짓기는 PlanSteps, 판 위의 점선은 TendPlan.

const GO := "부르는 길 찾기"
const WHY := "한 가지 칸만 바꿔서는 어려워요."
const FINDING := "이리저리 바꿔 보는 중"
const HOW := "점선을 누르면 칠해져요.\n같은 땅이면 다른 칸도 돼요."
const WAIT := "이제 기다려 봐요."
const EARLY := "벌써 올랐어요. 마저 칠하면 더 좋아요."
const LESS := "칸을 더 적게"
const MORE := "더 많이"
const MORE_ALONE := "칸을 더 많이"
const SAME := "더 바꿔도 이 길이 가장 나아요."
const LOST := "땅이 달라졌어요. 다시 찾아볼까요?"


static func lv_word(L: int) -> String:
	return str(Game.content.words.LV[clampi(L, 0, 2)])


## 드는 돈 한 줄의 글(앞에 동전 기호가 붙음)
static func cost_text(cost: float) -> String:
	if cost > 0:
		return Num.js_str(cost) + " 들어요"
	if cost < 0:
		return Num.js_str(-cost) + " 돌아와요"
	return "돈은 들지 않아요"


## 다른 이웃 한 줄. up은 함께 오르는 이웃, down은 낮아지는 이웃(기록에 거의 없는 땅일 때만 드물게)
static func others(res: Dictionary, id: String) -> Dictionary:
	var up := []
	var down := []
	var spd: Dictionary = res.get("species", {})
	for o in spd:
		if str(o) == id or not Game.content.sp.has(o):
			continue
		var b := int(spd[o].get("before", 0))
		var a := int(spd[o].get("after", b))
		if a > b:
			up.append(str(Game.content.sp[o].name))
		elif a < b:
			down.append(str(Game.content.sp[o].name))
	var text := "다른 이웃은 그대로예요"
	if not down.is_empty():
		text = Text.josa(Text.join_names(down), "은/는") + " 오기 어려워질 수 있어요"
	elif up.size() > 2:
		text = "다른 이웃 " + str(up.size()) + "종도 함께 올라요"
	elif not up.is_empty():
		text = Text.join_names(up) + "도 함께 올라요"
	return {"up": up, "down": down, "text": text}


## 길을 못 찾았을 때: 왜 없는지 한 줄, 다음에 해 볼 것 한 줄. money와 cheapest(가장 싼 칸 값)로 돈 때문인지를 가름
static func fail_lines(res: Dictionary, id: String, budget: int, has_hint: bool, money: float, cheapest: float) -> Array:
	var nm := Text.josa(str(Game.content.sp[id].name), "을/를")
	var hint := "위의 귀띔처럼 한 가지씩 바꿔 보세요."
	match str(res.get("reason", "")):
		"already_high":
			return ["지금 땅으로도 잘 올 수 있어요.", "바꾸지 말고 기다려 봐요."]
		"out_of_range":
			return ["이런 땅은 본 적이 없어서 길을 못 찾았어요.", "다른 땅도 섞은 뒤 다시 찾아보세요."]
		"no_gain":
			if money < cheapest:
				return ["돈이 모자라 바꿀 수 있는 칸이 없어요.", "아침에 돈이 들어오면 다시 찾아보세요."]
			var why := str(budget) + "칸까지 바꿔서는 " + nm + " 부를 길이 없어요."
			if money < cheapest * (budget + 1):
				return [why, hint if has_hint else "돈을 조금 모은 뒤 다시 찾아보세요."]
			return [why, hint if has_hint else ("칸을 더 많이 바꿔 볼까요?" if budget < 5 else "돌봄을 놓고 며칠 지켜봐요.")]
		"no_valid":
			return ["다른 이웃까지 지키면서 부를 길은 못 찾았어요.", hint if has_hint else ("칸을 더 많이 바꿔 볼까요?" if budget < 5 else "땅을 한두 칸 바꾼 뒤 다시 찾아보세요.")]
	return ["이 구역은 아직 길을 찾을 수 없어요.", "이웃을 눌러 까닭을 읽어 보세요."]


## 남은 것을 말하는 작은 글
static func left_text(done: int, all: int) -> String:
	return HOW if done == 0 else "좋아요. 점선이 " + str(all - done) + "칸 남았어요."


## 예보 막대인데 다음 획이 칠한 만큼 차오름(value 1.4면 '보통'이고 다음 획이 열에 넷).
## 예보 창은 칠할 때마다 새로 지어지므로 움직이던 자리를 store["shown"]에 남겨 이어 감
class Bar:
	extends UiKit.Meter
	var value := 0.0
	var shown := 0.0
	var store: Dictionary

	func _init(to: float, s: float, keep: Dictionary) -> void:
		super(int(to), false, s)
		value = to
		store = keep
		shown = to if TendPlan.still() else float(keep.get("shown", to))
		keep["shown"] = shown

	func _process(dt: float) -> void:
		if shown == value:
			return
		shown = move_toward(shown, value, dt * maxf(0.8, absf(value - shown) * 3.0))
		store["shown"] = shown
		queue_redraw()

	func _draw() -> void:
		var C := NotebookTheme.C
		var h := size.y
		var bw := size.x / 3.6
		var L := clampi(int(floorf(shown + 0.001)), 0, 2)
		var col: Color = [C.lvm_low, C.lvm_mid, C.lvm_high][L]
		var next: Color = [C.lvm_low, C.lvm_mid, C.lvm_high][mini(2, L + 1)]
		var hs := [h * 0.375, h * 0.69, h]
		var list := []
		for i in 3:
			var x := i * bw * 1.3
			var p0 := Vector2(x + bw * 0.4, h - bw * 0.45)
			var p1 := Vector2(x + bw * 0.4 + hs[i] * 0.16, h - hs[i] + bw * 0.45)
			list.append([p0, p1, bw * 0.8, col if i <= L else Color(C.line, 0.55)])
			var part := shown - L
			if i == L + 1 and part > 0.01:
				list.append([p0, p0.lerp(p1, part), bw * 0.8, next])
		UiShape.strokes(get_canvas_item(), list)


## 연필로 그은 짧은 화살(지금에서 바꾼 뒤로)
class Arrow:
	extends Control

	func _init(s: float) -> void:
		custom_minimum_size = Vector2(s * 1.5, s)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c: Color = NotebookTheme.C.ink_2
		var th := maxf(2.0, h * 0.09)
		var tip := Vector2(w * 0.94, h * 0.5)
		UiShape.strokes(get_canvas_item(), [
			[Vector2(w * 0.06, h * 0.56), Vector2(w * 0.5, h * 0.47), th, c], [Vector2(w * 0.5, h * 0.47), tip, th, c],
			[tip, Vector2(w * 0.72, h * 0.27), th, c], [tip, Vector2(w * 0.74, h * 0.75), th, c]])
