class_name CallBook
extends RefCounted
## 이웃의 울음소리(실제 녹음) 자료(GD-46). 표는 res://data/calls.json, 소리는 res://assets/audio/calls/.
## 종을 늘리거나 끄는 것은 표만 고침. 파일이 없거나 표가 깨졌으면 그 종은 조용함(오류 줄도 없음).
## 언제 누가 우는가도 여기서 고름(pick). 트는 것은 AudioRoot.
##
## 두루미와 소쩍새는 합성음(SoundBank)이 있음. 표의 on 이 참이고 파일이 있으면 녹음, 아니면 합성음.

## 합성음이 있는 종과 그 소리의 이름
const SYNTH := {"crane": "crane", "scopsowl": "hoot"}
## 제 박자로 따로 우는 종(소쩍새: 밤에 6~13초마다. AudioRoot._maybe_hoot). pick 이 고르지 않음
const OWN_TIME := ["scopsowl"]
## 이 상태의 이웃은 울지 않음(놀라거나, 숨거나, 물속이거나, 떠나는 중)
const SILENT := ["alert", "away", "flee", "hide", "dive"]
const DEFAULT_VOLUME := 0.28
## 같은 종이 다시 울기까지(초). 표의 gap 이 없을 때
const DEFAULT_GAP := 60.0
## 두루미 합성음의 사이(초). 녹음이 없던 때와 같음
const SYNTH_GAP := 5.0
## 쌍안경으로 보는 이웃은 이만큼 더 자주 뽑힘(다른 종 하나가 1)
const LOOK_WEIGHT := 3.0

## 자료 파일의 자리. 시험이 다른 파일로 바꿔 볼 수 있게 static var 로 둠
static var data_path := "res://data/calls.json"

## 종 id 마다 표의 한 줄
var rows: Dictionary = {}
## 종 id -> AudioStream. 켜져 있고 파일이 있는 종만
var streams: Dictionary = {}

var _last := {}  # 종 id -> 마지막으로 운 때(초)


func _init() -> void:
	rows = load_rows()
	for sp in rows:
		var s := _stream_of(rows[sp])
		if s != null:
			streams[sp] = s


## 이 종의 녹음을 쓰는가(켜져 있고 파일이 있음)
func has(sp: String) -> bool:
	return streams.has(sp)


## 울 수 있는 종인가(녹음이나 합성음이 있음)
func can_call(sp: String) -> bool:
	return has(sp) or SYNTH.has(sp)


func volume(sp: String) -> float:
	return clampf(float(rows.get(sp, {}).get("volume", DEFAULT_VOLUME)), 0.0, 1.0)


func gap(sp: String) -> float:
	return maxf(0.0, float(rows[sp].get("gap", DEFAULT_GAP))) if has(sp) else SYNTH_GAP


## 이 종이 울었다고 적어 둠
func mark(sp: String, now: float) -> void:
	_last[sp] = now


## 지금 울 이웃 하나를 고름. 없으면 null
##   actors   와 있는 이웃(Actor)
##   phase    지금의 때(dawn, day, dusk, night). 그 종의 dayPart 에 없으면 울지 않음
##   now      소리의 시계(초)
##   look_sp  쌍안경으로 보고 있는 종(없으면 "")
## 종을 먼저 고르고(수가 많은 종이 더 자주 울지 않게) 그 종 가운데 하나를 고름
func pick(actors: Array, phase: String, now: float, look_sp: String, rng: RandomNumberGenerator) -> Node3D:
	var by := {}
	for a in actors:
		var sp := str(a.sp)
		if a.gone or a.leaving or a.intruder or a.guest or a.state in SILENT:
			continue
		if sp in OWN_TIME or not can_call(sp) or now - float(_last.get(sp, -INF)) < gap(sp):
			continue
		if not phase in _day_part(sp):
			continue
		if not by.has(sp):
			by[sp] = []
		by[sp].append(a)
	if by.is_empty():
		return null
	var total := 0.0
	for sp in by:
		total += LOOK_WEIGHT if sp == look_sp else 1.0
	var r := rng.randf() * total
	var got: String = by.keys()[-1]
	for sp in by:
		r -= LOOK_WEIGHT if sp == look_sp else 1.0
		if r < 0.0:
			got = sp
			break
	return by[got][rng.randi() % by[got].size()]


static func _day_part(sp: String) -> Array:
	return Game.content.sp[sp].dayPart if Game.content != null and Game.content.sp.has(sp) else []


## 표의 한 줄이 가리키는 소리. 꺼졌거나 파일이 없으면 null
static func _stream_of(row: Dictionary) -> AudioStream:
	return MusicPlayer.load_stream(str(row.get("file", ""))) if Num.truthy(row.get("on", false)) else null


## 표 전체(종 id 마다 한 줄). 없거나 깨졌으면 빈 사전
static func load_rows() -> Dictionary:
	if not FileAccess.file_exists(data_path):
		return {}
	var d = Num.parse_json(FileAccess.get_file_as_string(data_path))
	var c = d.get("calls") if d is Dictionary else null
	var out := {}
	if c is Dictionary:
		for sp in c:
			if c[sp] is Dictionary:
				out[sp] = c[sp]
	return out


## 출처 화면의 줄. 이 판에 든 이웃 가운데 녹음을 쓰는 종마다 한 줄: "종 이름, 녹음한 이. 이용 허락. 출처 주소"
static func credit_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var all := load_rows()
	for sp in Game.visible_species():
		var row: Dictionary = all.get(str(sp.id), {})
		if _stream_of(row) == null:
			continue
		var line := str(sp.name)
		if str(row.get("by", "")) != "":
			line += ", " + str(row.by)
		for k in ["license", "source"]:
			if str(row.get(k, "")) != "":
				line += ". " + str(row[k])
		out.append(line)
	return out
