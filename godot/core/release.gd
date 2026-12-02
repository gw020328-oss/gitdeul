class_name Release
extends RefCounted
## 이번에 내는 판의 설정(data/release.json). 첫 판은 겨울 들녘 한 구역만 담음(엔진_옮기기/출시_계획.md, 일 G15).
## 설정이 꺼져 있거나 파일이 없으면 "모두 열림"이고, 규칙은 웹 판과 같게 돎(금본 비교, 균형 모의).
##
##   var r := Release.load_file()        data/release.json을 읽음
##   var r := Release.all_open()         모두 열림(웹 판과 같음)
##   r.zones                             이 판에 든 구역 id. 모두 열림이면 네 구역
##   r.has_zone("stream")                이 판에 든 구역인가
##   r.unlock_next                       어려운 발길이 깃들면 다음 구역이 열리는가(이 판에 든 구역까지만)
##   r.map, r.album                      지도 창, 사진첩 창을 두는가
##   r.about, r.ending_title, r.ending_text, r.privacy_url, r.support_url   화면에 쓰는 글과 주소(비면 그 줄을 보이지 않음)

const PATH := "res://data/release.json"
const ALL_ZONES := ["field", "stream", "forest", "coast"]

var on := false
var name := "모두 열림"
var zones: Array = ALL_ZONES.duplicate()
var unlock_next := true
var map := true
var album := true
var about := ""
var ending_title := ""
var ending_text := ""
var privacy_url := ""
var support_url := ""


static func all_open() -> Release:
	return Release.new()


## 파일을 읽음. 없거나 on이 거짓이면 모두 열림
static func load_file(path: String = PATH) -> Release:
	var r := Release.new()
	if not FileAccess.file_exists(path):
		return r
	var d = Num.parse_json(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		push_error("못 읽음: " + path)
		return r
	r.about = str(d.get("about", ""))
	var e: Dictionary = d.get("ending", {})
	r.ending_title = str(e.get("title", ""))
	r.ending_text = str(e.get("text", ""))
	r.privacy_url = str(d.get("privacyUrl", ""))
	r.support_url = str(d.get("supportUrl", ""))
	if not Num.truthy(d.get("on")):
		return r
	r.on = true
	r.name = str(d.get("name", "첫 판"))
	var zs: Array = d.get("zones", [])
	if zs.size() > 0:
		r.zones = zs.filter(func(z): return z in ALL_ZONES)
	r.unlock_next = Num.truthy(d.get("unlockNext", true))
	r.map = Num.truthy(d.get("map", true))
	r.album = Num.truthy(d.get("album", true))
	return r


func has_zone(id: String) -> bool:
	return id in zones
