class_name WalkStandIns
extends Node3D
## 대역 이웃. 이웃의 움직임(G6)이 서기 전까지 바라보기와 쌍안경을 시험하려고 가만히 세워 두는 모형.
## 그룹 "actors" 에 들고, G6 에 바라는 꼴(sp, move, state, gone, intruder, guest)을 그대로 가짐.
## 개발 판의 "대역 이웃" 단추, 시험, 그림 찍기에서만 부름. G6 의 이웃이 있으면 부르지 않음.

const MOVE := {"crane": "walker", "stork": "walker", "swan": "floater", "mallard": "floater", "mandarin": "floater", "kestrel": "hover"}
const MODEL := {"crane": "crane_meshy_color", "stork": "stork_meshy_color", "swan": "swan_meshy_color"}


## 지금 판에 와 있는 이웃을 대역으로 세움. 판이 시작 전이면 새 판을 열고, 두루미와 큰고니는 꼭 오게 함
static func summon(walk: Node, want: Array = ["crane", "swan"]) -> WalkStandIns:
	var old := walk.get_tree().get_first_node_in_group("walk_stand_ins")
	if old:
		old.free()
	if Game.sim == null:
		return null
	if not Num.truthy(Game.state.get("started")):
		Game.new_game("", "")
	var zid := String(Game.state.zone)
	for id in want:
		if Game.content.sp.has(id) and String(Game.content.sp[id].zone) == zid:
			Game.sim.ensure_here(zid, id)
	var n := WalkStandIns.new()
	n.name = "StandIns"
	n.add_to_group("walk_stand_ins")
	walk.add_child(n)
	n.top_level = true
	n.build(walk, zid)
	return n


func build(walk: Node, zid: String) -> void:
	var here: Dictionary = Game.state.z[zid].here
	var body: WalkBody = walk.body
	var i := 0
	for id in here:
		var h: Dictionary = here[id]
		if Num.truthy(h.get("away")) or not Game.content.sp.has(id):
			continue
		var c := WorldHex.center_k(String(h.cell)) * Terrain.U
		var count := 2 if MOVE.get(id, "") in ["walker", "floater"] else 1
		for j in count:
			var a := Vector2(cos(i * 2.4 + j * 2.1), sin(i * 2.4 + j * 2.1)) * (0.5 + 0.6 * j)
			add_one(id, c + a, body.ground(c.x + a.x, c.y + a.y), i * 1.3 + j)
		i += 1


func add_one(id: String, p: Vector2, y: float, yaw: float) -> Node3D:
	var a := StandIn.new()
	a.sp = id
	a.move = String(MOVE.get(id, "ground"))
	a.name = "StandIn_" + id
	add_child(a)
	a.global_position = Vector3(p.x, y, p.y)
	a.rotation.y = yaw
	var path := "res://assets/animals/%s.glb" % MODEL.get(id, id)
	if ResourceLoader.exists(path):
		var m: Node = (load(path) as PackedScene).instantiate()
		a.add_child(m)
		var ap := m.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if ap and ap.has_animation("idle"):
			ap.play("idle")
	return a


## 가만히 서 있는 이웃 하나
class StandIn:
	extends Node3D
	var sp := ""
	var move := "ground"
	var state := "idle"
	var gone := false
	var intruder := false
	var guest := false
	var h := 0.0  # 키(m). 0이면 모름(고리는 발 위 0.15m)

	func _ready() -> void:
		add_to_group(WalkWatch.ACTOR_GROUP)
