class_name Content
extends RefCounted
## 구역과 종의 내용(웹 판 content.js. GD.ZONES, GD.SP, GD.NEWS 등).
## 바탕 자료(data/base.json, 웹 판 data_base.js) 위에 내용 자료(data/content/*.json, 웹 판 demo_content)를 덮어씀.
## 게임 코드는 여기서 만든 zones, sp, news만 봄. 값의 꼴은 웹 판과 같은 Dictionary(열쇠도 같음).
##
##   var c := Content.new()          자료를 읽어 만듦(한 번 만들어 두고 같이 씀. Game.content)
##   c.zones                         구역 목록. 구역 하나는 { id, name, tiles, items, tile{}, item{}, paintTiles, base, species, hard, cfg, ready, ... }
##   c.zone("field")                 구역 하나
##   c.sp["crane"]                   종 하나 { id, name, zone, tier, kind, likes, dislikes, itemLikes, dayPart, hidden, traces, stages, story, stub, ... }
##   c.allsp                         모든 종(웹 판 GD.ALLSP, 이름표 차례)
##   c.intruder["bass"]              불청객
##   c.news_text(["guest"], "field") 소식 글(앞에서부터 이 구역에 맞는 첫 글)
##   c.vis_h("riffle")               칸의 높이(웹 판 GD.vis.tile(id).h. 규칙은 물고기 칸을 고를 때만 씀)
##   c.words                         낱말(웹 판 GD.TIER, GD.LV, GD.STG, GD.TRACE, GD.BASIS, GD.KEEPER)

const BASE_PATH := "res://data/base.json"
const CONTENT_DIR := "res://data/content/"

## 자료의 아이템 id를 게임 코드가 쓰는 id로 맞춤
const ITEM_ALIAS := {"signpost": "sign", "screen": "blind"}
const TIER_ORDER := {"hard": 0, "seldom": 1, "often": 2}

var base: Dictionary          ## 웹 판 GD.BASE
var zones: Array = []         ## 웹 판 GD.ZONES
var sp: Dictionary = {}       ## 웹 판 GD.SP
var allsp: Array = []         ## 웹 판 GD.ALLSP
var intruder: Dictionary = {} ## 웹 판 GD.INTRUDER
var news: Dictionary = {}     ## 웹 판 GD.NEWS
var decor: Array = []         ## 웹 판 GD.DECOR
var words: Dictionary = {}
var info: Dictionary = {}     ## 웹 판 GD.contentInfo

var _zone_by_id: Dictionary = {}
var _vis: Dictionary
var _vis_cache: Dictionary = {}
var _guess: Array = []


const ZONE_DECOR_PATH := "res://data/zone_decor.json"


func _init(content_override: Variant = null) -> void:
	var b: Dictionary = Cfg.read_json(BASE_PATH)
	base = b.base
	decor = b.decor
	_vis = b.vis
	for g in _vis.guess:
		var re := RegEx.new()
		re.compile(g[0])
		_guess.append([re, g[1]])
	words = Cfg.words()
	var C: Dictionary = content_override if content_override != null else read_content()
	_build(C, b.zoneCfg)
	# 구역마다 놓는 것(서식지 요소와 꾸밈). 공통 꾸밈(decor)과 따로 둠
	var zd = Cfg.read_json(ZONE_DECOR_PATH) if FileAccess.file_exists(ZONE_DECOR_PATH) else {}
	for z in zones:
		z.decor = zd.get(z.id, []) if zd is Dictionary else []
		z.decorBy = by_id(z.decor)


## data/content/의 세 파일을 웹 판 build.py가 만드는 GD_CONTENT 꼴로 읽음
static func read_content() -> Dictionary:
	var C := {}
	for pair in [["zones.json", "zones"], ["species.json", "species"], ["news.json", "news"]]:
		var path: String = CONTENT_DIR + pair[0]
		if not FileAccess.file_exists(path):
			continue
		var data: Dictionary = Cfg.read_json(path)
		C[pair[1]] = data.get(pair[1], [])
		if pair[1] == "zones" and data.has("intruders"):
			C["intruders"] = data["intruders"]
	return C


static func by_id(arr: Variant) -> Dictionary:
	var m := {}
	if arr == null:
		return m
	for o in arr:
		if typeof(o) == TYPE_DICTIONARY and Num.truthy(o.get("id")):
			m[o.id] = o
	return m


static func _assign(defaults: Dictionary, src: Variant) -> Dictionary:
	var o := defaults
	if typeof(src) == TYPE_DICTIONARY:
		o.merge(src, true)
	return o


func _build(C: Dictionary, zcfg_all: Dictionary) -> void:
	var czones := by_id(C.get("zones"))
	var cspecies := by_id(C.get("species"))
	var bzones := by_id(base.zones)
	var bspecies := by_id(base.species)
	var rest := {"id": "rest", "name": "쉴 자리", "placeOn": ["*"], "does": "사람이 들어가지 않는 조용한 자리를 남겨 둔다", "kind": "care", "engine": true}

	for row in base.zoneTable:
		var id: String = row[0]
		var src = czones.get(id, bzones.get(id, null))
		var cfg: Dictionary = zcfg_all.get(id, {})
		var z := _assign({"id": id, "name": row[1], "season": row[2], "order": row[3], "tiles": [], "items": [], "earn": {}, "intruder": null, "aiDetail": "lack", "walk": "", "dilemma": ""}, src)
		z.name = Num.or_(z, "name", row[1])
		z.season = Num.or_(z, "season", row[2])
		z.order = row[3]
		z.ready = src != null
		z.fromContent = czones.has(id)
		z.cfg = cfg
		var tiles := []
		for t in Num.or_(z, "tiles", []):
			var o := _assign({"goodFor": ""}, t)
			o.costLevel = Num.or_(o, "costLevel", "조금")
			tiles.append(o)
		z.tiles = tiles
		for t in cfg.get("extraTiles", []):
			if not tiles.any(func(o): return o.id == t.id):
				tiles.push_front(t.duplicate())
		var items := []
		for i in Num.or_(z, "items", []):
			var o := _assign({"placeOn": ["*"], "does": "", "kind": "care"}, i)
			o.id = ITEM_ALIAS.get(o.id, o.id)
			items.append(o)
		z.items = items
		if z.get("item_blind_any") != false:
			for it in items:
				if it.id == "blind":
					it.placeOn = ["*"]
					break
		if src != null and not items.any(func(o): return o.id == "rest"):
			items.append(rest.duplicate(true))
		z.earn = Num.or_(z, "earn", {})
		var big = z.earn.get("big")
		if Num.truthy(big) and Num.truthy(big.get("id")) and not tiles.any(func(t): return Num.truthy(t.get("earns")) or t.id == big.id):
			tiles.append({"id": big.id, "name": big.get("name"), "goodFor": "돈이 된다. " + str(Num.or_(big, "price", "")), "costLevel": "많이", "earns": true})
		for t in tiles:
			t.money = Num.truthy(t.get("earns")) or (Num.truthy(big) and big.get("id") == t.id)
			t.fixed = Num.truthy(t.get("fixed")) or t.id in cfg.get("fixed", [])
			if t.money:
				t.costLevel = "아주 많이"
		for d in decor:
			if d.occupy and not tiles.any(func(t): return t.id == d.id):
				tiles.append({"id": d.id, "name": d.name, "goodFor": d.does, "costLevel": "조금", "decor": true})
		# 자바스크립트에서는 없는 열쇠가 거짓이라, 고도에서 바로 읽을 수 있게 세 표시를 늘 둠
		for t in tiles:
			t.money = Num.truthy(t.get("money"))
			t.fixed = Num.truthy(t.get("fixed"))
			t.decor = Num.truthy(t.get("decor"))
		z.tile = by_id(tiles)
		z.item = by_id(items)
		z.paintTiles = tiles.filter(func(t): return not t.money and not t.fixed and not Num.truthy(t.get("decor")))
		var cbase = cfg.get("base")
		if Num.truthy(cbase) and z.tile.has(cbase):
			z.base = cbase
		else:
			z.base = z.paintTiles[0].id if z.paintTiles.size() > 0 else null
		if Num.truthy(cfg.get("smallOn")):
			z.smallOn = cfg.smallOn
		else:
			z.smallOn = [z.paintTiles[0].id] if z.paintTiles.size() > 0 else []
		z.cropOn = Num.or_(cfg, "cropOn", [])
		z.hasWalk = Num.truthy(cfg.get("hasWalk"))
		z.keeper = Num.or_(z, "title", words.KEEPER.get(id))
		z.species = []
		zones.append(z)
		_zone_by_id[id] = z

	for row in base.speciesTable:
		var id: String = row[0]
		var src = cspecies.get(id, bspecies.get(id, null))
		var s := _assign({"id": id, "name": row[1], "zone": row[2], "tier": row[3], "kind": row[4], "sci": "", "badges": [], "badgesChecked": false, "dayPart": ["dawn", "day", "dusk"], "hidden": false,
			"basis": "model", "likes": [], "dislikes": [], "stages": {}, "traces": ["footprint"], "story": {"text": "", "sources": [], "checked": false}}, src)
		s.name = Num.or_(s, "name", row[1])
		s.zone = row[2]
		s.tier = Num.or_(s, "tier", row[3])
		s.kind = Num.or_(s, "kind", row[4])
		s.stub = src == null
		s.fromContent = cspecies.has(id)
		s.stages = _assign({"visit": "", "stay": "", "settle": ""}, Num.or_(s, "stages", {}))
		s.story = _assign({"text": "", "sources": [], "checked": false}, Num.or_(s, "story", {}))
		if not Num.truthy(s.get("dayPart")) or s.dayPart.size() == 0:
			s.dayPart = ["dawn", "day", "dusk"]
		s.traces = Num.or_(s, "traces", [])
		var il := []
		for l in Num.or_(s, "itemLikes", []):
			var o: Dictionary = l.duplicate()
			o.item = ITEM_ALIAS.get(l.item, l.item)
			il.append(o)
		s.itemLikes = il
		sp[id] = s
		var z = zone(row[2])
		if z != null:
			z.species.append(s)
	for z in zones:
		Num.stable_sort(z.species, func(a, b): return TIER_ORDER[a.tier] - TIER_ORDER[b.tier])
		z.hard = z.species.filter(func(s): return s.tier == "hard")
	for row in base.speciesTable:
		allsp.append(sp[row[0]])

	for row in base.intruderTable:
		intruder[row[0]] = {"id": row[0], "name": row[1], "zone": row[2], "kind": row[3]}
	for o in C.get("intruders", []):
		if typeof(o) == TYPE_DICTIONARY and Num.truthy(o.get("id")) and intruder.has(o.id):
			var zid = intruder[o.id].zone
			intruder[o.id].merge(o, true)
			intruder[o.id].zone = zid

	news = by_id(base.news)
	for n in C.get("news", []):
		if typeof(n) == TYPE_DICTIONARY and Num.truthy(n.get("id")):
			news[n.id] = n

	info = {
		"zones": zones.filter(func(z): return z.fromContent).map(func(z): return z.id),
		"species": allsp.filter(func(s): return s.fromContent).size(),
		"stubs": allsp.filter(func(s): return s.stub).size(),
	}


func zone(id: String) -> Variant:
	return _zone_by_id.get(id)


## ids를 앞에서부터 찾아, 이 구역에 쓸 수 있는 첫 글을 줌
func news_text(ids: Variant, zone_id: String) -> String:
	var list: Array = ids if typeof(ids) == TYPE_ARRAY else [ids]
	for id in list:
		var n = news.get(id)
		if n != null and (not Num.truthy(n.get("zone")) or n.zone == "*" or n.zone == zone_id):
			return n.text
	return ""


## 칸의 높이(웹 판 GD.vis.tile(id).h). 목록에 없는 칸은 이름으로 어림함
func vis_h(id: String) -> float:
	if _vis.h.has(id):
		return _vis.h[id]
	if _vis_cache.has(id):
		return _vis_cache[id]
	for g in _guess:
		if g[0].search(id) != null:
			_vis_cache[id] = float(_vis.h[g[1]])
			return _vis_cache[id]
	_vis_cache[id] = float(_vis.fallbackH)
	return _vis_cache[id]


## 물의 높이(웹 판 GD.vis.WL)
func vis_wl() -> float:
	return _vis.WL
