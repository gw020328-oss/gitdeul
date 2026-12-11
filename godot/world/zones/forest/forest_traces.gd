class_name ForestTraces
extends Node3D
## 여름 숲의 흔적(규원: "숲은 나무 위 관찰대에서 보고, 흔적으로 알아본다"). 숲의 이웃은 숨어 있어 잘 안 보이니
## 와 있는 동안 늘 흔적을 남김(보이는 때가 아니어도). 보이기만 하고 규칙은 건드리지 않음.
##
## - 들름(단계 1): 스쳐 간 기척. 땅의 이웃은 발자국 둘, 나무의 이웃은 줄기 밑에 떨어진 잎 몇 장
## - 머묾(단계 2): 되풀이해 쓰는 자리. 밟혀 다져진 자리와 발자국 여럿(나무의 이웃은 줄기 밑에 쌓인 잎과 다져진 자리)
## - 깃듦(단계 3): 그 자리에 계속 남는 표식. 종마다의 습성은 도감의 "실제 이야기"(data/content/species.json 의 story, checked)에
##   적힌 것만 넣음. 나머지 종은 공통 꼴(다져진 자리와 발자국이 늘 남음)
##     산양: 같은 자리에 똥을 눔(똥 자리)
##     하늘다람쥐: 가지 위 둥지(원주 조사에서 둥지 15곳 가운데 13곳)
##     소쩍새, 솔부엉이: 사람이 달아 준 새집(인공둥지)에서 새끼를 침
##     오소리: 굴에서 삶(굴 입구와 파낸 흙)
##     다람쥐: 열매와 씨앗을 땅속 굴로 옮겨 모음(작은 굴 입구)
##     청설모: 씨앗을 숨겨 둠(흙을 판 자국 여럿)
##     멧토끼: 가는 가지를 비스듬하고 매끈하게 잘라 먹음, 똥은 누렇고 둥글납작함
## 표식 하나는 그물 하나(ForestProps.Bag, 꼭짓점 빛깔, 재질 하나)라 그리기 한 번. 자리는 그 이웃이 와 있는 칸(Z.here[sp].cell).
## 나무의 이웃은 그 칸(없으면 이웃 칸)의 앉을 자리(scatter.perches) 곁

const U := 2.7
const REFRESH := 1.0
## 땅의 표식은 실제 크기보다 키워 그림(덩어리진 그림 방향, 폰 화면에서 읽히게). 가지에 거는 표식은 제 크기
const SCALE := 1.7
const OWN := {
	"goral": "latrine",
	"flyingsquirrel": "drey",
	"scopsowl": "nestbox",
	"hawkowl": "nestbox",
	"badger": "sett",
	"chipmunk": "hole",
	"redsquirrel": "cache",
	"hare": "browse",
}
## 나무 위에 사는 이웃(흔적이 줄기 밑과 가지에 남음)
const TREE_SP := ["flyingsquirrel", "scopsowl", "hawkowl", "redsquirrel"]

const C_PRINT := Color("4a3b2e")
const C_WORN := Color("7d6a4c")
const C_LEAF := Color("8a7a3c")
const C_LEAF2 := Color("a08a46")
const C_DUNG := Color("3a2f26")
const C_DUNG_HARE := Color("9c8550")
const C_SOIL := Color("6b5236")
const C_HOLE := Color("1e1915")
const C_TWIG := Color("6c5548")
const C_CUT := Color("e0cfa4")

var world: Node3D
var marks := {}  # sp -> {stage, node}
var _left := 0.0


func setup(w: Node3D) -> void:
	world = w
	name = "ForestTraces"


func _ready() -> void:
	refresh()


func _process(dt: float) -> void:
	_left -= dt
	if _left <= 0.0:
		_left = REFRESH
		refresh()


## 지금 와 있는 이웃과 단계를 읽어 흔적을 맞춤
func refresh() -> void:
	var want := wanted()
	for sp in marks.keys():
		if not want.has(sp) or int(want[sp].stage) != int(marks[sp].stage) or str(want[sp].cell) != str(marks[sp].cell):
			if is_instance_valid(marks[sp].node):
				marks[sp].node.queue_free()
			marks.erase(sp)
	for sp in want:
		if not marks.has(sp):
			var n := build(String(sp), int(want[sp].stage), str(want[sp].cell))
			add_child(n)
			marks[sp] = {"stage": int(want[sp].stage), "cell": str(want[sp].cell), "node": n}


## 보일 흔적: sp -> {stage, cell}. 숲에 와 있으면(떠나 있지 않으면) 보이는 때가 아니어도 남음
func wanted() -> Dictionary:
	var out := {}
	if Game.state == null or Game.sim == null or Game.content == null or not Game.state.z.has("forest"):
		return out
	var Z: Dictionary = Game.state.z.forest
	for sp_id in Z.get("here", {}):
		if not Game.content.sp.has(sp_id):
			continue
		var h = Z.here[sp_id]
		if Num.truthy(h.get("away")):
			continue
		var st: int = Game.sim.stage(sp_id)
		if st <= 0:
			continue
		out[sp_id] = {"stage": mini(st, 3), "cell": str(h.get("cell", "0,0"))}
	return out


## 깃듦 표식의 갈래: 종마다의 것(OWN) 또는 "common"
static func kind_of(sp_id: String, st: int) -> String:
	if st == 1:
		return "pass"
	if st == 2:
		return "stay"
	return OWN.get(sp_id, "common")


# ---------------------------------------------------------------- 자리

func _h(x: float, z: float) -> float:
	if world != null and world.has_method("height_at"):
		return float(world.call("height_at", x, z))
	return 0.12 * U


## 땅의 이웃의 자리(미터): 칸 가운데에서 종 이름으로 정한 만큼 비킴. 물(계곡 칸의 냇물)이면 칸 안의 마른 곳을 찾음
func ground_spot(sp_id: String, cell: String) -> Vector2:
	var c := WorldHex.center_k(cell)
	var hsh := float(hash(sp_id) % 1000) / 1000.0
	for i in 12:
		var a := hsh * TAU + i * 2.4
		var p := (c + Vector2(cos(a), sin(a)) * (0.18 + 0.12 * hsh + 0.03 * i)) * U
		if _dry(p):
			return p
	return (c + Vector2(cos(hsh * TAU), sin(hsh * TAU)) * 0.25) * U


func _dry(p: Vector2) -> bool:
	if world == null or world.get("terrain") == null:
		return true
	return _h(p.x, p.y) > float(world.terrain.wl) * U + 0.03


## 나무의 이웃의 자리: [가지 자리 Vector3(미터), 가지가 뻗은 쪽 Vector2]. 그 칸이나 이웃 칸에 앉을 자리가 없으면 null
func tree_spot(sp_id: String, cell: String) -> Variant:
	if world == null or world.get("scatter") == null:
		return null
	var sc = world.scatter
	var keys := [cell]
	for nk in WorldHex.neighbors(cell):
		keys.append(nk)
	for k in keys:
		var ps: Array = sc.perches.get(k, [])
		if ps.is_empty():
			continue
		var ys: Array = sc.perch_yaw.get(k, [])
		var i := absi(hash(sp_id)) % ps.size()
		var yaw: float = float(ys[i]) if i < ys.size() else 0.0
		return [ps[i], Vector2(cos(yaw), -sin(yaw))]
	return null


# ---------------------------------------------------------------- 짓기

## 표식 하나. 이름 "Trace_<종>_<단계>", 아래에 그물 하나(이름은 갈래), meta kind
func build(sp_id: String, st: int, cell: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Trace_%s_%d" % [sp_id, st]
	var kind := kind_of(sp_id, st)
	var tree := sp_id in TREE_SP
	var ts = tree_spot(sp_id, cell) if tree else null
	if ts == null and (kind == "drey" or kind == "nestbox"):
		kind = "common"  # 곁에 나무가 없으면 걸 데가 없음
	n.set_meta("kind", kind)
	n.set_meta("sp", sp_id)
	var b := ForestProps.Bag.new()
	var r := WorldNoise.NoiseRng.new(absi(hash(sp_id)) % 9973 + st * 17)
	var base: Vector2
	var branch := Vector3.ZERO
	var dir := Vector2(1, 0)
	if ts != null:
		branch = ts[0]
		dir = ts[1]
		base = Vector2(branch.x, branch.z) - dir * 1.3  # 줄기 곁(가지 자리에서 줄기 쪽으로)
	else:
		base = ground_spot(sp_id, cell)
	var g := _h(base.x, base.y)
	n.position = Vector3(base.x, g, base.y)
	n.set_meta("at", Vector2(base.x, base.y))
	match kind:
		"pass":
			if tree:
				_leaves(b, r, 3, 0.5)
			else:
				_prints(b, r, 2, 0.0)
		"stay":
			_worn(b, 0.55)
			if tree:
				_leaves(b, r, 8, 0.7)
			else:
				_prints(b, r, 6, 0.0)
		"latrine":
			_worn(b, 0.28)
			_dung(b, r, 18, 0.14, C_DUNG, 0.032, 1.0)
		"drey":
			_leaves(b, r, 4, 0.6)
			_drey(b, branch - n.position)
		"nestbox":
			_leaves(b, r, 3, 0.5)
			_nestbox(b, branch - n.position, dir)
		"sett":
			_sett(b, r, dir)
		"hole":
			_hole(b, r)
		"cache":
			_cache(b, r)
		"browse":
			_browse(b, r)
			_dung(b, r, 8, 0.18, C_DUNG_HARE, 0.036, 0.55)
		_:
			_worn(b, 0.6)
			_prints(b, r, 6, 0.0)
	if kind != "drey" and kind != "nestbox":
		n.scale = Vector3.ONE * SCALE
	var mi := MeshInstance3D.new()
	mi.name = kind.capitalize().replace(" ", "")
	mi.mesh = b.to_mesh()
	mi.mesh.surface_set_material(0, ForestProps.material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


## 발자국: 작은 납작한 타원 한 쌍씩, 한 줄로 걸어간 꼴
func _prints(b: ForestProps.Bag, r: WorldNoise.NoiseRng, k: int, y0: float) -> void:
	var a := r.next() * TAU
	var f := Vector3(cos(a), 0, sin(a))
	var s := Vector3(-f.z, 0, f.x)
	for i in k:
		var c := f * (float(i) - k * 0.5) * 0.28 + s * (0.06 if i % 2 == 0 else -0.06)
		for side in [-1.0, 1.0]:
			b.sphere(c + s * side * 0.022 + Vector3(0, y0 + 0.004, 0), Vector3(0.02, 0.006, 0.04), 2, 6, C_PRINT)


## 밟혀 다져진 둥근 자리(옅은 흙빛)
func _worn(b: ForestProps.Bag, rad: float) -> void:
	b.sphere(Vector3(0, 0.0, 0), Vector3(rad, 0.012, rad * 0.8), 2, 10, C_WORN)


## 떨어진 잎: 납작한 타원 몇 장
func _leaves(b: ForestProps.Bag, r: WorldNoise.NoiseRng, k: int, spread: float) -> void:
	for i in k:
		var a := r.next() * TAU
		var d := r.next() * spread
		var c := C_LEAF if i % 2 == 0 else C_LEAF2
		b.sphere(Vector3(cos(a) * d, 0.008, sin(a) * d), Vector3(0.05, 0.006, 0.03), 2, 6, c)


## 똥: 작은 알갱이 무더기
func _dung(b: ForestProps.Bag, r: WorldNoise.NoiseRng, k: int, spread: float, c: Color, size: float, flat: float) -> void:
	for i in k:
		var a := r.next() * TAU
		var d := sqrt(r.next()) * spread
		var y := size * flat * (1.0 + 0.8 * float(d < spread * 0.4) * r.next())
		b.sphere(Vector3(cos(a) * d + 0.12, y, sin(a) * d), Vector3(size, size * flat, size), 3, 6, c)


## 하늘다람쥐의 가지 위 둥지: 잔가지와 잎을 둥글게 뭉친 덩이(지름 약 0.3m)
func _drey(b: ForestProps.Bag, at: Vector3) -> void:
	var c := at + Vector3(0, 0.12, 0)
	b.sphere(c, Vector3(0.17, 0.14, 0.16), 4, 8, C_TWIG)
	b.sphere(c + Vector3(0.03, 0.06, -0.02), Vector3(0.13, 0.09, 0.12), 3, 7, C_LEAF)


## 줄기에 단 새집(인공둥지). 가지 자리보다 조금 아래, 줄기 곁에서 가지 쪽을 봄
func _nestbox(b: ForestProps.Bag, at: Vector3, dir: Vector2) -> void:
	var trunk := at - Vector3(dir.x, 0, dir.y) * 1.1
	var c := trunk + Vector3(dir.x, 0, dir.y) * 0.32 + Vector3(0, -0.25, 0)
	b.box(c, Vector3(0.22, 0.3, 0.22), ForestProps.WOOD)
	b.box(c + Vector3(0, 0.17, 0), Vector3(0.3, 0.05, 0.3), ForestProps.BARK_DARK)
	b.sphere(c + Vector3(dir.x, 0, dir.y) * 0.112 + Vector3(0, 0.04, 0), Vector3(0.04, 0.04, 0.04), 2, 6, C_HOLE)


## 오소리 굴: 비탈에 난 어두운 입구와 앞에 부채꼴로 쌓인 파낸 흙
func _sett(b: ForestProps.Bag, r: WorldNoise.NoiseRng, dir: Vector2) -> void:
	var a := r.next() * TAU
	var f := Vector3(cos(a), 0, sin(a))
	b.sphere(Vector3(0, 0.08, 0), Vector3(0.45, 0.22, 0.42), 3, 9, C_SOIL)
	b.sphere(f * 0.3 + Vector3(0, 0.1, 0), Vector3(0.18, 0.13, 0.06), 3, 8, C_HOLE)
	for i in 5:
		var s := Vector3(-f.z, 0, f.x) * (float(i) - 2.0) * 0.16
		b.sphere(f * 0.62 + s + Vector3(0, 0.02, 0), Vector3(0.12, 0.04, 0.1), 2, 6, C_SOIL)


## 다람쥐의 땅속 굴 입구: 작고 동그란 구멍과 둘레의 흙
func _hole(b: ForestProps.Bag, r: WorldNoise.NoiseRng) -> void:
	b.sphere(Vector3(0, 0.0, 0), Vector3(0.16, 0.02, 0.16), 2, 8, C_SOIL)
	b.sphere(Vector3(0, 0.012, 0), Vector3(0.045, 0.012, 0.045), 2, 8, C_HOLE)
	_prints(b, r, 2, 0.0)


## 청설모가 씨앗을 숨긴 자리: 흙을 판 작은 자국 여럿
func _cache(b: ForestProps.Bag, r: WorldNoise.NoiseRng) -> void:
	for i in 4:
		var a := r.next() * TAU
		var d := 0.15 + r.next() * 0.45
		var c := Vector3(cos(a) * d, 0.0, sin(a) * d)
		b.sphere(c, Vector3(0.07, 0.015, 0.06), 2, 7, C_SOIL)
		b.sphere(c + Vector3(0.05, 0.012, 0), Vector3(0.03, 0.01, 0.025), 2, 5, C_HOLE)


## 멧토끼가 먹은 가지: 땅에서 솟은 가는 가지 셋, 끝이 비스듬하고 매끈하게 잘려 밝은 속이 보임
func _browse(b: ForestProps.Bag, r: WorldNoise.NoiseRng) -> void:
	for i in 3:
		var a := r.next() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * (0.12 + 0.1 * i)
		var top := p + Vector3(0.03, 0.32 + 0.1 * r.next(), 0.0)
		b.cyl(p, top, 0.018, 0.015, 5, C_TWIG, false)
		# 비스듬히 잘린 끝: 기운 밝은 원판
		b.disc(top, 0.017, 6, C_CUT, Vector3(0.6, 1.0, 0.0).normalized())
