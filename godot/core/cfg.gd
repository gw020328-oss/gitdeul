class_name Cfg
extends RefCounted
## 숫자 모음(웹 판 config.js의 GD.CFG)과 낱말(GD.TIER, GD.LV 등).
## 숫자는 data/config.json 한 곳에 있음. JSON의 숫자는 고도에서 모두 실수로 읽힘(3은 3.0). 글에 넣을 때는 Num.js_str.
##   Cfg.d()                      GD.CFG 전체(Dictionary). 고치면 모두에게 바뀜(균형 모의의 GD_CFG 덮어쓰기)
##   Cfg.num("dayLen")            숫자 하나
##   Cfg.words()["LV"]            낱말

const PATH := "res://data/config.json"
const WORDS_PATH := "res://data/words.json"

static var _d: Dictionary = {}
static var _w: Dictionary = {}


static func d() -> Dictionary:
	if _d.is_empty():
		_d = read_json(PATH)
	return _d


static func words() -> Dictionary:
	if _w.is_empty():
		_w = read_json(WORDS_PATH)
	return _w


static func num(key: String) -> float:
	return float(d()[key])


## 파일을 처음부터 다시 읽음(시험에서 덮어쓴 값을 되돌릴 때)
static func reload() -> void:
	_d = read_json(PATH)
	_w = read_json(WORDS_PATH)


## 균형 모의의 GD_CFG='{"income":{"record":[2,3,5]}}'와 같은 덮어쓰기. 객체는 한 겹 합치고 나머지는 바꿈
static func override(o: Dictionary) -> void:
	var c := d()
	for k in o:
		if typeof(o[k]) == TYPE_DICTIONARY and typeof(c.get(k)) == TYPE_DICTIONARY:
			c[k].merge(o[k], true)
		else:
			c[k] = o[k]


static func read_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		push_error("못 읽음: " + path)
		return {}
	return Num.parse_json(text)
