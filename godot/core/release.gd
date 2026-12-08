class_name Release
extends RefCounted
## 이번에 내는 판의 설정(data/release.json, 일 G15).
## 지금(12월 6일, 규원이 정함)은 네 구역 판: 처음에는 겨울 들녘만 열리고, 어려운 발길이 깃들면 봄 냇가, 여름 숲, 가을 바닷가가
## 차례로 열림(웹 판과 같음). 들녘 한 구역만 담았던 TestFlight 1.0.0의 설정은 tests/fixtures/core/release_first.json.
## 설정이 꺼져 있거나 파일이 없으면 "모두 열림"이고, 규칙은 웹 판과 같게 돎(금본 비교, 균형 모의).
##
##   var r := Release.load_file()        data/release.json을 읽음
##   var r := Release.all_open()         모두 열림(웹 판과 같음)
##   r.zones                             이 판에 든 구역 id. 모두 열림이면 네 구역
##   r.has_zone("stream")                이 판에 든 구역인가
##   r.unlock_next                       어려운 발길이 깃들면 다음 구역이 열리는가(이 판에 든 구역까지만)
##   r.map, r.album                      지도 창, 사진첩 창을 두는가
##   r.team_tools                        팀 열쇠(팀 기기에서만 켜는 도구)를 두는가. 거짓이거나 없으면 켤 수 없고, 켜 둔 설정도 꺼진 것으로 침.
##                                       심사에 내는 판은 거짓(앱 스토어 지침 2.3.1, 숨은 기능 없음)
##   r.about, r.privacy_url, r.support_url   화면에 쓰는 글과 주소(비면 그 줄을 보이지 않음)
##   r.ending_title, r.ending_text       판 전체의 맺는 글. 이 판의 구역이 모두 완성된 뒤에만 글을 돌려주고, 그 전에는 빈 글
##                                       (그래서 구역 하나를 완성했을 때 화면은 웹 판의 구역 맺음 글을 씀). 늘 읽으려면 final_title, final_text

const PATH := "res://data/release.json"
const ALL_ZONES := ["field", "stream", "forest", "coast"]

var on := false
var name := "모두 열림"
var zones: Array = ALL_ZONES.duplicate()
var unlock_next := true
var map := true
var album := true
var team_tools := false
var about := ""
## 판 전체의 맺는 글(설정 파일 그대로)
var final_title := ""
var final_text := ""
## 이 판의 구역이 모두 완성됐는가. Sim이 넣음(Sim.release에 넣을 때)
var all_done_fn := Callable()
var ending_title: String:
	get:
		return final_title if _final() else ""
var ending_text: String:
	get:
		return final_text if _final() else ""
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
	r.final_title = str(e.get("title", ""))
	r.final_text = str(e.get("text", ""))
	r.privacy_url = str(d.get("privacyUrl", ""))
	r.support_url = str(d.get("supportUrl", ""))
	r.team_tools = d.get("teamTools", false) == true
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


func _final() -> bool:
	return not all_done_fn.is_valid() or bool(all_done_fn.call())
