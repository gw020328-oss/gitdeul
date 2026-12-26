class_name UiPlanLook
extends RefCounted
## 길잡이(GD-46)에 쓰는 글과 막대. 상태는 UiAiPanel, 짝짓기는 PlanSteps, 카드는 UiGuide, 판 위의 밝은 칸과 손가락은 TendPlan.

const GO := "길잡이"
const AGAIN := "이어 하기"
const NO_STEP := "흔적을 조사하면 발자국을 얻어요"
const WALK := "걷기"
## 근거 창에 두는 설명(글 줄인 꼴)
const NOTE := "길잡이: 바꿀 칸을 땅 위에서 하나씩 짚어 줘요. 한 번에 발자국 하나를 써요."
const WHY := "한 가지 칸만 바꿔서는 어려워요."
const FINDING := "찾는 중"
const DONE := "다 됐어요"
const KEPT := "그대로"


## 할 일 한 줄: "논 2칸 만들기"
static func job_text(zid: String, to: String, n: int) -> String:
	return str(Game.content.zone(zid).tile[to].name) + " " + str(n) + "칸 만들기"


## 다 했을 때 한 줄. 온다고 말하지 않음. 막대의 단계가 오르지 않았으면 그대로 말함
static func wait_text(id: String, rose: bool) -> String:
	return "이제 " + Text.josa(str(Game.content.sp[id].name), "을/를") + " 기다려 봐요" if rose else "조금 더 오기 좋아졌어요"


static func cost_text(cost: float) -> String:
	if cost > 0:
		return Num.js_str(cost) + " 들어요"
	if cost < 0:
		return Num.js_str(-cost) + " 돌아와요"
	return "돈은 들지 않아요"


## 올 가능성이 그대로인 다른 이웃(넷까지). 하나라도 낮아지는 답이면(기록에 거의 없는 땅) 말하지 않음
static func kept(res: Dictionary, id: String) -> Array:
	var out := []
	var spd: Dictionary = res.get("species", {})
	for o in spd:
		if str(o) == id or not Game.content.sp.has(o):
			continue
		var b := int(spd[o].get("before", 0))
		var a := int(spd[o].get("after", b))
		if a < b:
			return []
		if a == b:
			out.append(str(o))
	return out.slice(0, 4)


## 길이 없을 때 단추 자리의 한 줄. 까닭이 먼저 보이게
static func fail_line(res: Dictionary) -> String:
	match str(res.get("reason", "")):
		"no_step":
			return NO_STEP
		"money":
			return "돈이 " + Num.js_str(res.lack) + " 모자라요"
		"no_valid":
			return "다른 이웃이 떠날 수 있어요"
		"already_high":
			return "이미 오기 좋은 땅이에요"
		"out_of_range":
			return "이런 땅은 본 적이 없어요"
	return "칸 몇 개로는 아직 어려워요"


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
