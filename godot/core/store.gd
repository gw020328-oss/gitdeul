class_name Store
extends RefCounted
## 게임의 상태와 저장(웹 판 state.js. GD.S와 GD.state).
## 상태는 Dictionary 하나(Store.S, 웹 판 GD.S)에 다 들어 있고 꼴은 웹 판과 같음(v: 1). 웹 판에서 "파일로 내보내기"한 저장을 그대로 읽음.
## 저장 자리는 user://save.json(설계 9장). 쓸 때는 임시 파일에 쓰고 이름을 바꾸며, 앞의 것을 .bak으로 남김. 못 읽으면 .bak을 읽음.
## 쓰는 글은 웹 판 JSON.stringify와 바이트까지 같음(Num.js_json).
##
##   var st := Store.new(content)
##   st.load()            저장을 읽음. 없거나 못 읽으면 새 판. 읽었으면 true
##   st.S                 지금 판
##   st.save()            바뀔 때마다 부름. 조금 뒤에 한 번만 씀(Game이 장면마다 flush를 부름)
##   st.save_now()        곧바로 씀
##   st.reset()           새 판(기기 설정 S.settings는 남김)
##   st.export_text()     웹 판 "파일로 내보내기"와 같은 글
##   st.import_text(t)    파일에서 불러옴. 깃들 저장이 아니면 false

const SAVE_PATH := "user://save.json"
const VERSION := 1
## 바뀐 뒤 이만큼(초) 지나 한 번 씀(웹 판 800ms)
const SAVE_DELAY := 0.8

var content: Content
var S: Dictionary = {}
var path := SAVE_PATH
## 파일에 쓰지 않음(균형 모의, 금본 비교, 시험)
var disabled := false
var last_ok := true
var last_error := ""
var _dirty := false
var _dirty_at := 0.0


func _init(c: Content, save_path: String = SAVE_PATH) -> void:
	content = c
	path = save_path


func new_zone(z: Dictionary, open: bool) -> Dictionary:
	var tiles := {}
	var start: Dictionary = z.cfg.get("start", {}) if Num.truthy(z.get("cfg")) else {}
	for k in Hex.disk(int(Cfg.num("startRings"))):
		tiles[k] = start[k] if start.has(k) and z.tile.has(start[k]) else z.base
	return {
		"open": open, "done": false, "rings": Cfg.d().startRings,
		"tiles": tiles,       # 칸: "q,r" -> 칸 종류
		"items": {},          # 아이템: "q,r" -> { 아이템 id: 1 }
		"stock": {},          # 가진 것: 아이템 id -> 남은 개수
		"sold": {},           # 올해 작은 벌이를 한 칸
		"decor": {},          # 칸을 차지하지 않는 꾸밈: "q,r" -> 꾸밈 id
		"here": {},           # 오늘 와 있는 이웃: 종 id -> { cell, away }
		"traces": [],         # 오늘의 흔적
		"trash": [],          # 오늘의 폐비닐
		"guest": null,        # 오늘 온 손님: { state: 'waiting' | 'taken' | 'sent' }
		"intruder": null,     # 들어와 있는 불청객: { id, days }
		"hardCame": false,    # 어려운 발길이 한 번이라도 왔는가
		"cleaned": 0,
	}


func fresh() -> Dictionary:
	var CFG := Cfg.d()
	var s := {
		"v": VERSION, "zone": "field", "mode": "tend",
		"year": 1, "day": 1, "clock": 0, "money": CFG.startMoney,
		"started": false,
		"keeper": "", "park": "",
		"tut": {"done": false, "step": 0},
		"seen": {},
		"settings": {"quality": CFG.defaultQuality, "sound": true, "autoChecked": false, "look": 1},
		"flags": {"careOpen": false, "allOpen": false},
		"comfort": {}, "met": {}, "rec": {}, "recInfo": {}, "traceRec": {}, "names": {}, "settledOn": {}, "firstDay": {},
		"photo": {"lens": ["base"], "use": "base", "n": 0, "alb": {}},
		"house": {"wall": []},
		"z": {},
		"today": null,
		"annals": [],
	}
	var i := 0
	for z in content.zones:
		if z.ready:
			s.z[z.id] = new_zone(z, i == 0)
		i += 1
	for sp in content.allsp:
		s.comfort[sp.id] = 0
		s.rec[sp.id] = 0
	return s


## 저장된 내용에 새로 생긴 칸이 빠져 있으면 채움(판 1에서 1로 옮기는 첫 함수. 판 번호가 바뀌면 migrate_1_to_2 등을 더함)
func patch(s: Dictionary) -> Dictionary:
	var F := fresh()
	if not s.has("tut"):
		s.tut = {"done": Num.truthy(s.get("started")), "step": 0}
	for k in F:
		if not s.has(k):
			s[k] = F[k]
	for k in F.settings:
		if not s.settings.has(k):
			s.settings[k] = F.settings[k]
	for k in F.flags:
		if not s.flags.has(k):
			s.flags[k] = F.flags[k]
	for z in content.zones:
		if not z.ready:
			continue
		if not s.z.has(z.id):
			s.z[z.id] = F.z[z.id]
		var Z: Dictionary = s.z[z.id]
		var FZ: Dictionary = F.z[z.id]
		for k in FZ:
			if not Z.has(k):
				Z[k] = FZ[k]
		# 자료가 바뀌어 없어진 칸 종류는 바탕 칸으로 돌림
		for k in Z.tiles:
			if not z.tile.has(Z.tiles[k]):
				Z.tiles[k] = z.base
	for sp in content.allsp:
		if not s.comfort.has(sp.id):
			s.comfort[sp.id] = 0
		if not s.rec.has(sp.id):
			s.rec[sp.id] = 0
	if not s.z.has(s.zone) or not s.z[s.zone].open:
		s.zone = "field"
	if not Cfg.d().quality.has(s.settings.quality):
		s.settings.quality = Cfg.d().defaultQuality
	return s


## 깃들 저장 꼴인가(웹 판 load와 importText의 확인)
static func is_save(s: Variant, need_day: bool = false) -> bool:
	if typeof(s) != TYPE_DICTIONARY:
		return false
	if not s.has("v") or float(s.v) != VERSION or not Num.truthy(s.get("z")):
		return false
	if need_day and typeof(s.get("day")) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	return true


func _read(p: String) -> Variant:
	if not FileAccess.file_exists(p):
		return null
	var text := FileAccess.get_file_as_string(p)
	if text == "":
		return null
	var data = Num.parse_json(text, true)
	return data if is_save(data) else null


## 저장을 읽음. 못 읽으면 .bak을 읽고, 그것도 못 읽으면 새 판. 읽었으면 true
func load() -> bool:
	var s = null if disabled else _read(path)
	if s == null and not disabled:
		s = _read(path + ".bak")
		if s != null:
			push_warning("[깃들] 저장을 못 읽어 앞의 저장(.bak)을 읽었어요")
	if s != null:
		S = patch(s)
		return true
	S = fresh()
	return false


func to_text(indent: int = 0) -> String:
	return Num.js_json(S, indent)


func save_now() -> bool:
	_dirty = false
	if disabled:
		return true
	var raw := to_text()
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_ok = false
		last_error = error_string(FileAccess.get_open_error())
		return false
	f.store_string(raw)
	f.close()
	var dir := DirAccess.open(path.get_base_dir())
	var name := path.get_file()
	if dir.file_exists(name):
		if dir.file_exists(name + ".bak"):
			dir.remove(name + ".bak")
		dir.rename(name, name + ".bak")
	var err := dir.rename(tmp.get_file(), name)
	last_ok = err == OK
	last_error = "" if last_ok else error_string(err)
	return last_ok


## 바뀔 때마다 부르면 조금 뒤에 한 번만 저장함. 실제로 쓰는 것은 flush(now)
func save() -> void:
	if not _dirty:
		_dirty = true
		_dirty_at = Time.get_ticks_msec() / 1000.0


## 미뤄 둔 저장을 씀. Game이 장면마다 부름. 바로 쓰려면 force
func flush(force: bool = false) -> void:
	if _dirty and (force or Time.get_ticks_msec() / 1000.0 - _dirty_at >= SAVE_DELAY):
		save_now()


func reset() -> void:
	if not disabled:
		for p in [path, path + ".bak"]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
	var keep = S.get("settings") if not S.is_empty() else null
	S = fresh()
	if keep != null:
		S.settings = keep


## 웹 판 "파일로 내보내기"와 같은 글(JSON.stringify(GD.S, null, 1))
func export_text() -> String:
	return to_text(1)


## 웹 판 "파일로 내보내기"의 파일 이름
func export_name() -> String:
	return "깃들_저장_" + Num.js_str(S.year) + "해_" + Num.js_str(S.day) + "일.json"


## 파일에서 불러옴. 깃들 저장 파일이 아니면 false
func import_text(text: String) -> bool:
	var data = Num.parse_json(text, true)
	if not is_save(data, true):
		last_error = "깃들 저장 파일이 아니에요"
		return false
	S = patch(data)
	save_now()
	return true


# ---------------------------------------------------------------- 주인공 꾸미기

## 주인공 꾸미기(걷는 화면의 사람 모형, modes/walk/README.md "주인공 꾸미기"). 조각 -> "#RRGGBB".
## 고른 뒤에만 S.avatar 에 둠(고르기 전의 저장 글은 1.0 판과 같음). 새 판이면 지워짐
const LOOK_KEY := "avatar"
## 첫 값(임시 모형의 빛깔). 고르지 않았거나 빈 값이면 이것
const LOOK_FIRST := {"hat": "#DBCCA8", "coat": "#6B8566", "bag": "#8C5C3D"}


## 꾸미기 값을 약속의 꼴로: 세 조각 모두 "#RRGGBB"(대문자). 빈 값, 못 읽는 값, 빠진 열쇠는 첫 값. 모르는 열쇠는 뺌
static func fill_look(v: Variant) -> Dictionary:
	var out := LOOK_FIRST.duplicate()
	if v is Dictionary:
		for k: String in LOOK_FIRST:
			var c: Variant = v.get(k)
			if c is String and Color.html_is_valid(c.strip_edges()):
				c = Color.html(c.strip_edges())
			if c is Color:
				out[k] = "#" + (c as Color).to_html(false).to_upper()
	return out


## 지금 판의 꾸미기(늘 세 조각이 다 있음)
func avatar_look() -> Dictionary:
	return fill_look(S.get(LOOK_KEY))


## 꾸미기를 판에 둠(빈 값과 빠진 열쇠는 첫 값). 조금 뒤에 씀
func set_avatar_look(v: Dictionary) -> void:
	S[LOOK_KEY] = fill_look(v)
	save()
