class_name TendMode
extends Node3D
## 가꾸는 화면. 주인은 G3. 웹 판 tend.js를 옮김. 약속은 modes/README.md, 조작은 설계 5장.
## 켜진 화면만 카메라와 입력을 가짐(Bus.mode).
##
## 조작
##   손가락(몸짓 읽개 Gestures): 누르기 칸 바꾸기, 도구를 든 채 끌기 이어 칠하기, 도구 없이 끌기 판 돌리기,
##     두 손가락 벌리기 당기고 밀기, 비틀기 판 돌리기, 두 손가락 끌기 판 옮기기, 길게 누르기 칸의 풀이
##   마우스와 키(웹 판과 같음): 왼쪽 누르기와 끌기 칸 바꾸기, 오른쪽과 가운데 끌기 판 돌리기, 휠 당기고 밀기,
##     Q와 E 판 돌리기, 마우스를 올리면 칸의 풀이, Ctrl+Z(맥 Cmd+Z) 되돌리기
## 밖에서 부르는 것(G7의 도구 칸이 씀): set_tool(id), set_item(id), set_small(), set_tool_dict(t), tool, tool_id, tool_kind(),
##   undo_last(), can_undo(), stroke_info(), set_dev_bar(on). 자세한 것은 README.md

const MODE_ID := "tend"
const U := 2.7
## 웹 판 tend.js의 카메라: 거리 4.15 x 구역 반지름 x 줌, 높이각 0.54, 처음 방위 0.677, 시야 29도, (0, -0.75, 0)을 봄
const CAM_K := 4.15
const CAM_EL := 0.54
const CAM_AZ := 0.677
const CAM_FOV := 29.0
## 되돌렸음, 한 칸에 도구를 씀(해 보기가 받음, ui/tutorial/lessons.gd)
signal undone
signal used(tool: Dictionary)
const CAM_LOOK_Y := -0.75 * U
## 손가락일 때의 높이각(라디안). 웹 판 0.54(31도)는 먼 줄 칸이 눌려 손가락 폭을 얻으려면 판이 화면을 넘음
const TOUCH_EL := 0.8
const ZOOM_MIN := 0.45
const ZOOM_MAX := 1.5
## 손가락 폭(뷰포트 좌표). 애플이 권하는 누르는 것의 가장 작은 크기 44pt를, 아이폰 가로 높이 393pt가 뷰포트 1080이 되게 바꾼 값
const FINGER := 121.0
## 판 돌리기의 빠르기. 웹 판은 화면 점 하나에 0.006(창 폭 1440쯤). 뷰포트 1920에 맞춤
const ROT_PER_PX := 0.0045
const KEY_ROT := 1.1
## 칸의 풀이가 뜨기까지 마우스를 올려 두는 시간
const HINT_SEC := 0.45
## 손가락을 뗀 뒤에도 닿은 칸을 보여 두는 시간
const TOUCH_KEEP := 0.6

const SWATCH := {
	"paddy": "cdb47c", "marsh": "8f9a6b", "water": "86aebd", "reedbed": "c2a467", "grass": "cfc48f",
	"wood": "6f9a5c", "house": "b9a27c", "greenhouse": "eef1ee", "path": "bfa77e", "pavilion": "a4855c",
}

@onready var cam: Camera3D = $Camera

var gestures: Gestures
var marks: TendMarks
var bar: TendDevBar
## 판 위의 칸 꼬리표(드는 돈)와 한 번 묻기(이웃이 있는 칸). 3차 회의 피드백
var overlay: TendOverlay
## 길잡이가 판 위에 밝게 남긴 칸과 손가락(TendPlan). 밝은 칸을 누르면 그 땅이 도구로 들리고 바로 칠해짐
var plan: TendPlan
## 방금 밝은 칸을 눌러 칠한 칸. 손끝이 떠날 때까지 "이미 논" 같은 꼬리표를 띄우지 않음
var _plan_cell := ""
## 칸 꼬리표를 띄우는가(찍기와 시험이 끌 수 있음)
var show_cost_tag := true
var undo := TendUndo.new()
var world: Node = null

var az := CAM_AZ
## 높이각. 손가락이면 TOUCH_EL(칸이 덜 눌려 보여 손가락 폭을 얻기 쉬움)
var el := CAM_EL
var zoom := 1.0
var pan := Vector2.ZERO
## 든 도구. 비면 손(도구 없음). 웹 판의 tool {t, id}
var tool: Dictionary = {}
var tool_id := ""
## 마지막으로 칠한 칸(한 붓 안에서 같은 칸을 두 번 칠하지 않음)
var _last_key := ""
var _last_pos := Vector2.ZERO
var _painting := false
var _rotating := false
var _mouse_rot := false
var _mouse_paint := false
var _hover_pos := Vector2(-1, -1)
var _hover_key := ""
var _hover_t := 0.0
var _touch_key := ""
var _touch_t := 0.0
var _long := false
var _on := false
var _touch_zoom_set := false
## 묻는 중인 칸(이웃이 있는 칸). 비면 묻는 중이 아님
var _ask_k := ""
## 이웃이 있는 칸을 바꾸기 전에 묻는가(시험이 끌 수 있음)
var ask_here := true
## 오늘 물은 칸("해|날|구역|칸")
var _asked := {}
const ASK_TEXT := "여기 이웃이 있어요. 바꾸면 놀라요."
## 찍기 도구가 쓰는 개발용: 0보다 크면 이 device의 마우스 사건만 받음(창 위의 진짜 마우스가 끼어들지 않게)
var only_mouse_device := 0
## 개발용 띠(땅 고르기 단추와 되돌리기)를 보이는가. 진짜 도구 칸은 ui/(G7)의 것이라 처음에는 끔.
## 켜는 법: set_dev_bar(true), 또는 실행할 때 -- --tend-dev-bar
var dev_bar_on := false


func _ready() -> void:
	cam.fov = CAM_FOV
	cam.far = 400.0
	cam.near = 0.5
	world = get_node_or_null("/root/Main/World")
	marks = TendMarks.new()
	marks.name = "Marks"
	marks.world = world
	add_child(marks)
	gestures = Gestures.new()
	gestures.name = "Gestures"
	add_child(gestures)
	_wire_gestures()
	_make_bar()
	overlay = TendOverlay.new()
	add_child(overlay)
	plan = TendPlan.new()
	add_child(plan)
	plan.setup(self)
	Bus.mode.connect(_apply)
	Bus.land.connect(_on_land)
	Bus.objects.connect(_check_undo)
	Bus.actors.connect(func(): _check_undo(); _refresh_here())
	Bus.ui.connect(_check_undo)
	Bus.morning.connect(func(): undo.clear(); _refresh_bar(); _refresh_here())
	Bus.zone.connect(func(_z): undo.clear(); set_tool(""))
	Bus.built.connect(func(_z): _refresh_marks())
	Bus.input_kind.connect(_on_input_kind)
	get_viewport().size_changed.connect(_place_cam)
	_dev_start()
	if OS.is_debug_build() and "--tend-dev-bar" in OS.get_cmdline_user_args():
		dev_bar_on = true
	_apply(Game.mode)
	set_tool("")
	if Game.input_kind == Game.INPUT_TOUCH:
		fit_touch_zoom()


func _apply(mode_id: String) -> void:
	_on = mode_id == MODE_ID
	visible = _on
	process_mode = Node.PROCESS_MODE_INHERIT if _on else Node.PROCESS_MODE_DISABLED
	cam.current = _on
	bar.visible = _on
	bar.show_strip(dev_bar_on)
	if overlay != null:
		overlay.visible = _on
		overlay.hide_tag()
		overlay.close_ask()
	if plan != null:
		plan.set_on(_on)
	gestures.reset()
	_end_stroke()
	if _on:
		_place_cam()
		# 걷는 화면에서 새로 적은 이웃이 있을 수 있음
		_refresh_here()


## 개발 중에 판이 시작되지 않았으면 엶(이어 할 저장이 있으면 이어 함). G7의 첫 화면이 서면 지움
func _dev_start() -> void:
	if Game.sim == null or Num.truthy(Game.state.get("started")):
		return
	if OS.is_debug_build():
		if Game.has_save():
			Game.continue_game()
		else:
			Game.new_game()


## 개발용 띠를 지금 배치(PC, 폰)에 맞춰 다시 만듦
func _make_bar() -> void:
	if bar != null:
		bar.free()
	bar = TendDevBar.new()
	bar.name = "DevBar"
	add_child(bar)
	bar.build(_paint_tiles(), func(id): return swatch(id))
	bar.tool_picked.connect(func(id): set_tool("" if id == tool_id else id))
	bar.undo_pressed.connect(undo_last)
	bar.show_tool(tool_id if tool_kind() == "tile" else "")
	bar.visible = _on
	bar.show_strip(dev_bar_on)
	_refresh_bar()


## 개발용 띠를 켜고 끔. 칸의 풀이(길게 누르기, 마우스 올리기)는 띠와 상관없이 늘 됨
func set_dev_bar(on: bool) -> void:
	dev_bar_on = on
	if bar != null:
		bar.show_strip(on)


func _on_input_kind(k: String) -> void:
	if k == Game.INPUT_TOUCH:
		fit_touch_zoom()


func zone_id() -> String:
	return str(Game.state.get("zone", "field"))


func _zone_state() -> Dictionary:
	return Game.state.z[zone_id()]


func _paint_tiles() -> Array:
	if Game.content == null:
		return []
	return Game.content.zone(zone_id()).paintTiles


static func swatch(id: String) -> Color:
	return Color(SWATCH.get(id, "bbbbbb"))


# ---------------------------------------------------------------- 카메라

func _zone_r_units() -> float:
	if world != null and world.get("terrain") != null:
		return world.zone_radius() / U
	return 3.76


## 카메라의 자리 (웹 판 TD.camPose)
func _place_cam() -> void:
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(vs.y, 1.0)
	var asp := maxf(1.0, 1.35 / maxf(0.5, aspect))
	var d := CAM_K * _zone_r_units() * zoom * asp * U
	var target := Vector3(pan.x, CAM_LOOK_Y, pan.y)
	cam.position = target + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * d
	cam.look_at(target, Vector3.UP)
	# 땅의 안개가 판 너머부터 차게(GD-0 넓은 땅 위의 가꿀 구역)
	if world != null and world.has_method("set_tend_view"):
		world.set_tend_view(d)
	# 칸 꼬리표가 판을 따라가게
	if overlay != null and overlay.tag != null and overlay.tag.visible and marks != null:
		_refresh_cursor()


func set_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	_clamp_pan()
	_place_cam()


func turn(da: float) -> void:
	az = wrapf(az + da, -PI, PI)
	_place_cam()


func _clamp_pan() -> void:
	# 당긴 만큼만 옮길 수 있음. 처음 크기(줌 1) 이상이면 판 가운데로
	var room := _zone_r_units() * U * clampf(1.0 - zoom, 0.0, 1.0)
	if pan.length() > room:
		pan = pan.normalized() * room


## 칸 하나가 화면에서 차지하는 크기(뷰포트 좌표의 짧은 변). 땅 높이를 따름
func cell_screen_size(k: String) -> float:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in 6:
		var c := TendMarks.corner_m(k, i)
		var p := cam.unproject_position(Vector3(c.x, _height(c.x, c.y), c.y))
		lo = lo.min(p)
		hi = hi.max(p)
	var s := hi - lo
	return minf(s.x, s.y)


## 판에서 가장 작게 보이는 칸의 크기
func smallest_cell() -> float:
	var m := INF
	for k in _zone_state().tiles:
		m = minf(m, cell_screen_size(k))
	return m


## 판의 칸들이 화면에서 차지하는 크기의 가운데값
func median_cell() -> float:
	var a: Array = []
	for k in _zone_state().tiles:
		a.append(cell_screen_size(k))
	a.sort()
	return a[a.size() / 2] if a.size() > 0 else 0.0


## 손가락으로 할 때의 처음 당김과 높이각: 카메라를 TOUCH_EL로 세우고, 칸의 가운데값이 손가락 폭(FINGER)보다 작지 않게 당김.
## 판이 화면보다 커지면 두 손가락으로 옮겨 봄. 줌 1보다 멀리는 밀지 않음
func fit_touch_zoom() -> float:
	if _touch_zoom_set or Game.content == null:
		return zoom
	_touch_zoom_set = true
	el = TOUCH_EL
	var z := 1.0
	set_zoom(z)
	while z > ZOOM_MIN and median_cell() < FINGER:
		z -= 0.01
		set_zoom(z)
	return zoom


# ---------------------------------------------------------------- 칸 고르기

func _height(x: float, z: float) -> float:
	if world != null and world.get("terrain") != null:
		return world.height_at(x, z)
	return 0.0


## 화면의 한 점이 가리키는 칸. 땅 높이를 따라 셈함(웹 판은 평면). 판 밖이면 ""
func cell_at(pos: Vector2) -> String:
	if Game.content == null:
		return ""
	var o := cam.project_ray_origin(pos)
	var d := cam.project_ray_normal(pos)
	if d.y > -1e-4:
		return ""
	var t := (0.0 - o.y) / d.y
	var p := o + d * t
	for i in 5:
		t = (_height(p.x, p.z) - o.y) / d.y
		p = o + d * t
	var k := WorldHex.at_k(p.x / U, p.z / U)
	return k if _zone_state().tiles.has(k) else ""


## 칸의 가운데가 화면 어디에 보이나(시험과 그림에 씀)
func cell_screen_pos(k: String) -> Vector2:
	var c := TendMarks.center_m(k)
	return cam.unproject_position(Vector3(c.x, _height(c.x, c.y), c.y))


# ---------------------------------------------------------------- 도구와 칸 바꾸기

## 땅 고르기. id가 비면 손(도구 없음). 다시 고르면 내려놓는 것은 부르는 쪽이 정함
func set_tool(id: String) -> void:
	set_tool_dict({} if id == "" else {"t": "tile", "id": id})


## 아이템(돌봄: 물꼬, 푯말 등) 들기. 칸을 누르면 놓고, 이미 놓인 칸을 누르면 거둠(Sim.apply의 item)
func set_item(id: String) -> void:
	set_tool_dict({} if id == "" else {"t": "item", "id": id})


## 작은 벌이(들녘은 볏짚 거두기) 들기. 끌면 이어서 함
func set_small() -> void:
	set_tool_dict({"t": "small"})


## 도구를 사전으로 듦. {} 손, {t: "tile", id}, {t: "item", id}, {t: "small"}, {t: "decor", id}. 웹 판 TD.tool과 같은 꼴
func set_tool_dict(t: Dictionary) -> void:
	var kind: String = str(t.get("t", ""))
	if not kind in ["", "tile", "item", "small", "decor"]:
		push_warning("모르는 도구: %s" % t)
		t = {}
		kind = ""
	if overlay != null and overlay.asking():
		overlay.close_ask()
		_ask_k = ""
	tool = t.duplicate()
	tool_id = "small" if kind == "small" else str(t.get("id", ""))
	if bar != null:
		bar.show_tool(tool_id if kind == "tile" else "")
	_refresh_marks()
	Bus.ui.emit()  # 화면 틀(G7)의 도구 칸이 든 것을 다시 그리게


## 든 도구의 갈래: "", "tile", "item", "small", "decor"
func tool_kind() -> String:
	return str(tool.get("t", ""))


## 끌어서 이어 칠하는 도구인가(웹 판과 같이 땅과 작은 벌이만). 아이템과 꾸밈은 누를 때마다 놓고 거두므로 끌면 판을 돌림
func _drag_paints() -> bool:
	return tool_kind() in ["tile", "small"]


func stroke_info() -> Dictionary:
	_check_undo()
	return {"changed": undo.stroke_count, "can_undo": undo.can_undo()}


func can_undo() -> bool:
	_check_undo()
	return undo.can_undo()


## 붓 밖에서 판이나 돈이 바뀌었으면 되돌리기 기록을 비움(땅 넓히기, 벌이, 손님, 불청객, 흔적, 다른 데서 칸 바꾸기, 해 넘김 들).
## 길마다 알림을 따로 받지 않고, 마지막 붓 뒤의 판 도장과 지금 판을 견줌. 그래서 나중에 생기는 길도 걸림
func _check_undo() -> void:
	if Game.state.is_empty() or undo.in_stroke():
		return
	if undo.stale(Game.state):
		undo.clear()
		_refresh_bar()


func _on_land(_z: String, _k: PackedStringArray, all: bool) -> void:
	# 판 전체가 바뀜(땅 넓히기, 새로 하기, 해 넘김)은 붓 안의 일이 아님
	if all and not undo.in_stroke():
		undo.clear()
	_check_undo()
	_refresh_marks()


func _begin_stroke() -> void:
	if undo.in_stroke():
		return
	undo.begin(Game.state, zone_id())
	_last_key = ""
	_painting = true


func _end_stroke() -> void:
	if undo.in_stroke():
		undo.end(Game.state)
	_painting = false
	_last_key = ""
	_refresh_bar()


## 칸 하나에 든 도구를 씀 (웹 판 use)
func use_cell(k: String) -> Dictionary:
	if k == "" or tool.is_empty() or k == _last_key:
		return {}
	_last_key = k
	# 이웃이 와 있는 칸을 바꾸려 하면 한 번 물음(같은 날 같은 칸은 다시 묻지 않음). 묻는 동안 그 칸은 그대로 둠
	if overlay != null and overlay.asking():
		return {}
	if ask_here and tool_kind() == "tile" and cursor_style(k) == "ok" and neighbour_at(k) != "" and not _asked.has(_ask_key(k)):
		_asked[_ask_key(k)] = true
		_ask_neighbour(k)
		return {"ok": false, "ask": true}
	var pv := TendText.preview(zone_id(), k, tool)
	var res: Dictionary = Game.sim.apply(zone_id(), k, tool)
	if res.get("ok", false):
		undo.changed_one()
		used.emit(tool)
	elif pv.state == "poor":
		# 왜 안 되는지: 드는 돈과 지금 돈
		res.msg = "돈이 모자라요"
		res.sub = Num.js_str(pv.cost) + " 들어요. 지금 " + Text.josa(Num.js_str(float(Game.state.money)), "이에요/예요") + ". 아침마다 수입이 들어와요."
	var msg: String = str(res.get("msg", ""))
	if msg != "":
		Bus.toast.emit(msg, str(res.get("sub", "")), 0)
		bar.say(msg)
	elif res.get("ok", false):
		bar.say("")
	_refresh_bar()
	_refresh_cursor()
	return res


## k 칸에 지금 와 있는(자리를 비키지 않은) 이웃의 id. 없으면 "". 판 위에 표시는 하지 않음(3차 회의, 규원이 고름)
func neighbour_at(k: String) -> String:
	var here: Dictionary = _zone_state().get("here", {})
	for id in here:
		var h = here[id]
		if h is Dictionary and str(h.get("cell", "")) == k and not Num.truthy(h.get("away")):
			return str(id)
	return ""


func _ask_key(k: String) -> String:
	return "%s|%s|%s|%s" % [Game.state.get("year", 0), Game.state.get("day", 0), zone_id(), k]


## "여기 이웃이 있어요. 바꾸면 놀라요" 묻기. 바꾸기를 고르면 그 칸을 한 붓으로 바꿈
func _ask_neighbour(k: String) -> void:
	if not _ready_overlay():
		return
	_ask_k = k
	var t := tool.duplicate()
	overlay.ask(ASK_TEXT, cell_screen_pos(k), func():
		_ask_k = ""
		# 묻는 동안 도구를 바꿨으면 바꾸지 않음
		if tool != t or not _zone_state().tiles.has(k):
			return
		_begin_stroke()
		_last_key = ""
		use_cell(k)
		_end_stroke(), func():
			_ask_k = ""
			_refresh_cursor())


## 화면의 a에서 b까지 지나는 칸을 차례로 칠함(빨리 끌어도 칸을 건너뛰지 않게)
func _paint_line(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 30.0))
	for i in range(1, n + 1):
		use_cell(cell_at(a.lerp(b, float(i) / n)))


## 밝은 칸(TendPlan)을 눌렀으면 그 땅을 들고 한 붓으로 바로 칠함. 밝은 칸이 아니면 거짓
func _tap_plan(pos: Vector2) -> bool:
	var k := plan.hit(pos)
	if k == "" or (overlay != null and overlay.asking()):
		return false
	var u := _game_ui()
	if u != null and str(u.state.get("tab", "tile")) != "tile":
		Bus.pal_tab.emit("tile")
	set_tool_dict(plan.tool_at(k))
	_begin_stroke()
	_plan_cell = k
	use_cell(k)
	_end_stroke()
	overlay.hide_tag()
	return true


## 마지막 붓을 되돌림(되돌리기 단추, Ctrl+Z)
func undo_last() -> bool:
	_end_stroke()
	_check_undo()
	var r := undo.undo(Game.state)
	if r.is_empty():
		return false
	Game.store.save()
	Bus.land.emit(r.zone, r.keys, false)
	Bus.ui.emit()
	bar.say("되돌렸어요")
	undone.emit()
	_refresh_bar()
	return true


# ---------------------------------------------------------------- 표시

func _refresh_marks() -> void:
	if marks == null or not marks.is_inside_tree() or Game.content == null:
		return
	marks.set_group(group_keys())
	_refresh_here()
	_refresh_cursor()
	_refresh_bar()


## 이웃 자리 표시를 다시 깖. 칸을 바꿔 이웃이 비키면 Bus.land, 날이 바뀌어 오고 가면 Bus.actors와 Bus.morning으로 옴
func _refresh_here() -> void:
	if marks == null or not marks.is_inside_tree() or Game.content == null or not Game.state.has("z"):
		return
	marks.set_here(here_keys())


## 도감에 적은(rec 1 이상) 이웃이 앉은 칸들. 비킨(away) 이웃은 뺌.
## 와 있기만 한 이웃은 sim.stage()가 1이어도(met) 표시하지 않음. 찾는 재미를 남김(GD-64)
func here_keys() -> Array:
	var keys := []
	var Z := _zone_state()
	var here: Dictionary = Z.get("here", {})
	var rec: Dictionary = Game.state.get("rec", {})
	for id in here:
		var h = here[id]
		if not (h is Dictionary) or Num.truthy(h.get("away")):
			continue
		if float(rec.get(id, 0)) < 1.0:
			continue
		var k := str(h.get("cell", ""))
		if k != "" and Z.get("tiles", {}).has(k) and not k in keys:
			keys.append(k)
	return keys


## 든 도구와 같은 것이 있는 칸들(무리 테두리): 땅이면 그 땅인 칸, 아이템이면 그것이 놓인 칸,
## 작은 벌이면 아직 거둘 수 있는 칸, 꾸밈이면 그 꾸밈이 놓인 칸
func group_keys() -> Array:
	var keys := []
	var Z := _zone_state()
	var kind := tool_kind()
	if kind == "":
		return keys
	var z: Dictionary = Game.content.zone(zone_id())
	for k in Z.tiles:
		match kind:
			"tile":
				if Z.tiles[k] == tool_id:
					keys.append(k)
			"item":
				if Num.truthy(Z.items.get(k, {}).get(tool_id)):
					keys.append(k)
			"small":
				if Z.tiles[k] in z.smallOn and not Num.truthy(Z.sold.get(k)):
					keys.append(k)
			"decor":
				if Z.decor.get(k) == tool_id:
					keys.append(k)
	return keys


func _refresh_bar() -> void:
	if bar != null and Game.state.has("money"):
		bar.show_info(float(Game.state.money), undo.stroke_count, undo.can_undo())


## 손끝 칸: 손가락이 닿은 칸이 먼저, 없으면 마우스가 올라간 칸
func _refresh_cursor() -> void:
	var k := _touch_key if _touch_key != "" else _hover_key
	if k == "" or not _zone_state().tiles.has(k):
		marks.set_cursor("", "")
		_show_cost_tag("")
		return
	marks.set_cursor(k, cursor_style(k), _tool_color())
	_show_cost_tag(k)


## 화면 틀(GameUi). 테마와 크기를 빌림
func _game_ui() -> Node:
	return get_node_or_null("../../UI")


## 판 위 층이 화면 틀의 지금 테마로 지어져 있게 함(화면 틀은 배치가 바뀌면 테마를 새로 지음)
func _ready_overlay() -> bool:
	if overlay == null:
		return false
	var u := _game_ui()
	var th = u.root.theme if u != null and u.get("root") is Control else null
	if overlay.tag == null or overlay.tag.theme != th:
		var was_asking := overlay.asking()
		overlay.setup(u)
		overlay.visible = _on
		if was_asking:
			_ask_k = ""
	return true


## 든 도구로 k 칸을 쓰면 드는 돈(또는 안 되는 까닭)을 칸 위에 띄움. 도구가 없거나 k가 비면 숨김
func _show_cost_tag(k: String) -> void:
	if not _ready_overlay():
		return
	if k != _plan_cell:
		_plan_cell = ""
	elif k != "" and not overlay.asking():
		overlay.hide_tag()
		return
	# 밝은 칸이면 든 도구가 무엇이든 그 칸이 바라는 땅으로 바뀜
	var with := plan.tool_at(k) if plan != null else {}
	if with.is_empty():
		with = tool
	if k == "" or with.is_empty() or not show_cost_tag or not _on or overlay.asking():
		overlay.hide_tag()
		return
	var pv := TendText.preview(zone_id(), k, with)
	overlay.show_tag(str(pv.text), cell_screen_pos(k), pv.state in ["poor", "block"])


const C_ITEM := Color("e2c77e")
const C_SMALL := Color("d9bf6a")


func _tool_color() -> Color:
	match tool_kind():
		"tile":
			return swatch(tool_id)
		"item", "decor":
			return C_ITEM
		"small":
			return C_SMALL
	return Color(0, 0, 0, 0)


## "ok" 바꿀(놓을, 거둘) 수 있음, "same" 이미 그 땅이거나 도구 없음, "block" 할 수 없음.
## 판단은 Sim.apply의 거절 조건과 같게 함(돈이 모자란 것은 치지 않음)
func cursor_style(k: String) -> String:
	var Z := _zone_state()
	var cur: String = Z.tiles.get(k, "")
	if tool.is_empty():
		return "same"
	var z: Dictionary = Game.content.zone(zone_id())
	var curT: Dictionary = z.tile.get(cur, {})
	var fixed: bool = Num.truthy(curT.get("fixed"))
	match tool_kind():
		"tile":
			if fixed:
				return "block"
			return "same" if cur == tool_id else "ok"
		"item":
			if Num.truthy(Z.items.get(k, {}).get(tool_id)):
				return "ok"  # 거둘 수 있음
			var def = z.item.get(tool_id)
			if def == null or fixed or (Num.truthy(curT.get("money")) and not cur in def.placeOn):
				return "block"
			if not "*" in def.placeOn and not cur in def.placeOn:
				return "block"
			if not Game.sim.item_open(zone_id(), tool_id):
				return "block"
			return "ok"
		"small":
			if not cur in z.smallOn or Num.truthy(Z.sold.get(k)):
				return "block"
			return "ok"
		"decor":
			if fixed:
				return "block"
			if Z.decor.get(k) == tool_id:
				return "ok"  # 거둘 수 있음
			var zdef = z.get("decorBy", {}).get(tool_id)
			if zdef != null and not Game.sim.decor_fits(z, zdef, cur):
				return "block"
			return "ok"
	return "same"


## 칸의 풀이 한두 줄
func hint_text(k: String) -> String:
	if k == "":
		return ""
	var z: Dictionary = Game.content.zone(zone_id())
	var cur: String = _zone_state().tiles.get(k, "")
	if not z.tile.has(cur):
		return ""
	var t: Dictionary = z.tile[cur]
	var s: String = t.name
	if Num.truthy(t.get("goodFor")):
		s += "\n" + str(t.goodFor)
	elif t.fixed:
		s += "\n바꿀 수 없는 칸이에요"
	# 놓인 아이템(쉴 자리처럼 모형이 작거나 없는 것도 알 수 있게)
	var names := []
	for id in _zone_state().items.get(k, {}):
		var def = z.item.get(id)
		names.append(def.name if def != null else id)
	if not names.is_empty():
		s += "\n놓인 것: " + ", ".join(names)
	return s


# ---------------------------------------------------------------- 장면마다

func _process(dt: float) -> void:
	var turn_in := Input.get_action_strength("turn_left") - Input.get_action_strength("turn_right")
	if turn_in != 0.0:
		turn(turn_in * dt * KEY_ROT)
	if _touch_key != "" and not gestures.busy():
		_touch_t -= dt
		if _touch_t <= 0.0:
			_touch_key = ""
			_refresh_cursor()
	# PC의 칸 풀이: 같은 칸에 마우스를 올려 두면
	if _hover_key != "" and Game.input_kind == Game.INPUT_PC and not _mouse_paint and not _mouse_rot:
		_hover_t += dt
		if _hover_t >= HINT_SEC and not bar.hint_visible():
			bar.show_hint(hint_text(_hover_key), _hover_pos, false)


# ---------------------------------------------------------------- 마우스와 키

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		if e.device == InputEvent.DEVICE_ID_EMULATION or Input.emulate_touch_from_mouse:
			return
		if only_mouse_device > 0 and e.device != only_mouse_device:
			return
		_mouse(e)
	elif e is InputEventKey and e.is_action_pressed("undo"):
		undo_last()
		get_viewport().set_input_as_handled()


func _mouse(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				if _blocked(b.position):
					return
				bar.show_hint("", b.position, false)
				# 밝은 칸은 누른 칸 하나만(끌어도 옆 칸으로 번지지 않게)
				if _tap_plan(b.position):
					get_viewport().set_input_as_handled()
					return
				_mouse_paint = true
				if not tool.is_empty():
					_begin_stroke()
					use_cell(cell_at(b.position))
					_last_pos = b.position
				elif cell_at(b.position) != "":
					_nudge_tools()
			else:
				_mouse_paint = false
				_end_stroke()
		elif b.button_index == MOUSE_BUTTON_RIGHT or b.button_index == MOUSE_BUTTON_MIDDLE:
			_mouse_rot = b.pressed
			bar.show_hint("", b.position, false)
		elif b.pressed and b.is_action("zoom_in"):
			set_zoom(zoom * 0.93)
		elif b.pressed and b.is_action("zoom_out"):
			set_zoom(zoom * 1.08)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		var m := e as InputEventMouseMotion
		if _mouse_rot:
			turn(-m.relative.x * ROT_PER_PX)
			return
		_hover(m.position)
		if _mouse_paint and _painting and _drag_paints():
			_paint_line(_last_pos, m.position)
			_last_pos = m.position


func _hover(pos: Vector2) -> void:
	_hover_pos = pos
	var k := cell_at(pos)
	if k != _hover_key:
		_hover_key = k
		_hover_t = 0.0
		bar.show_hint("", pos, false)
		_refresh_cursor()


# ---------------------------------------------------------------- 손가락

func _wire_gestures() -> void:
	gestures.finger_down.connect(_on_finger_down)
	gestures.tap.connect(_on_tap)
	gestures.drag_start.connect(_on_drag_start)
	gestures.drag.connect(_on_drag)
	gestures.drag_end.connect(func(_p): _finish_touch())
	gestures.cancel.connect(_finish_touch)
	gestures.long_press.connect(_on_long)
	gestures.long_press_move.connect(_on_long)
	gestures.long_press_end.connect(func(_p): _long = false; bar.show_hint("", Vector2.ZERO, true); _finish_touch())
	gestures.two_start.connect(func(_c): _touch_key = ""; _refresh_cursor())
	gestures.pinch.connect(func(f, _c): set_zoom(zoom / f))
	gestures.twist.connect(func(a, _c): turn(a))
	gestures.pan2.connect(_on_pan2)


func _touch_ok(pos: Vector2) -> bool:
	return not _blocked(pos)


## 이 점 위에 누르는 UI(화면 틀 G7의 단추, 패널, 창, 또는 개발용 띠)가 있는가. 있으면 땅에 쓰지 않음
func _blocked(pos: Vector2) -> bool:
	return bar.hit(pos) or UiHit.blocks(get_tree(), pos)


func _show_touch(k: String) -> void:
	_touch_key = k
	_touch_t = TOUCH_KEEP
	_refresh_cursor()


func _on_finger_down(_i: int, pos: Vector2) -> void:
	if gestures.state != Gestures.PENDING or not _touch_ok(pos):
		return
	bar.show_hint("", pos, true)
	_show_touch(cell_at(pos))


func _on_tap(pos: Vector2) -> void:
	if not _touch_ok(pos):
		return
	var k := cell_at(pos)
	_show_touch(k)
	if _tap_plan(pos):
		return
	if not tool.is_empty():
		_begin_stroke()
		use_cell(k)
		_end_stroke()
	elif k != "":
		_nudge_tools()


## 도구 없이 칸을 누름: 아래 도구 띠를 한 번 알아보게 함
func _nudge_tools() -> void:
	var u := _game_ui()
	if u != null and u.get("tools") != null:
		u.tools.nudge()


func _on_drag_start(pos: Vector2, start: Vector2) -> void:
	if not _touch_ok(start):
		return
	var k0 := cell_at(start)
	if _drag_paints() and k0 != "":
		_begin_stroke()
		use_cell(k0)
		_paint_line(start, pos)
		_last_pos = pos
		_show_touch(cell_at(pos))
	else:
		_rotating = true


func _on_drag(pos: Vector2, rel: Vector2) -> void:
	if _painting:
		_paint_line(_last_pos, pos)
		_last_pos = pos
		_show_touch(cell_at(pos))
	elif _rotating:
		turn(-rel.x * ROT_PER_PX)


func _on_long(pos: Vector2) -> void:
	if not _touch_ok(pos):
		return
	_long = true
	var k := cell_at(pos)
	_show_touch(k)
	bar.show_hint(hint_text(k), pos, true)


func _finish_touch() -> void:
	_rotating = false
	_end_stroke()
	_touch_t = TOUCH_KEEP


## 두 손가락 끌기로 판을 옮김(당겨 본 때만). 손가락 밑의 땅이 손가락을 따라오게
func _on_pan2(rel: Vector2, _c: Vector2) -> void:
	var vs := get_viewport().get_visible_rect().size
	var m_per_px := 2.0 * cam.position.distance_to(Vector3(pan.x, CAM_LOOK_Y, pan.y)) * tan(deg_to_rad(CAM_FOV * 0.5)) / maxf(vs.y, 1.0)
	var right := Vector2(cos(az), -sin(az))
	var fwd := Vector2(-sin(az), -cos(az))
	pan -= right * rel.x * m_per_px
	pan += fwd * rel.y * m_per_px / sin(el)
	_clamp_pan()
	_place_cam()
