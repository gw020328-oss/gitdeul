extends TestCase
## 이웃의 울음소리(GD-46): 표의 꼴, 파일이 없으면 조용함, 사이 규칙, 나오는 때, 쌍안경, 끄기, 출처 줄.
## 소리를 실제로 틀지는 않음(틀려 한 기록 AudioRoot.played 를 봄). 녹음 대신 짧은 소리를 코드로 만들어 user:// 에 두고 씀.

const DT := 1.0 / 30.0
const TMP_WAV := "user://test_call.wav"
const TMP_JSON := "user://test_calls.json"
const REAL := "res://data/calls.json"


## 짧은 소리 하나와 표를 만들고 그 표를 읽게 함. rows: 종 id -> 덮어쓸 값
func _book(rows: Dictionary) -> void:
	Synth.to_wav(Synth.hoot(), Synth.RATE).save_to_wav(TMP_WAV)
	var c := {}
	for sp in rows:
		var row := {"on": true, "file": TMP_WAV, "volume": 0.2, "gap": 0, "by": "Someone", "license": "CC BY 4.0", "source": "https://example.org/" + str(sp)}
		row.merge(rows[sp], true)
		c[sp] = row
	var f := FileAccess.open(TMP_JSON, FileAccess.WRITE)
	f.store_string(JSON.stringify({"calls": c}))
	f.close()
	CallBook.data_path = TMP_JSON


func _done() -> bool:
	CallBook.data_path = REAL
	for p in [TMP_WAV, TMP_JSON]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	return true


func _rig(phase: String = "day") -> AudioRoot:
	Game.new_game("", "")
	Game.state.settings.sound = true
	Game.state.clock = Game.sim.phase_start(phase) + 5.0
	var a := AudioRoot.new()
	add_node(a)
	return a


func _actors(a: AudioRoot, sps: Array) -> Array[Actor]:
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	a._process(DT)
	a._actors = root
	var out: Array[Actor] = []
	for i in sps.size():
		var c := root.spawn_one(sps[i], "bird", "walker", "0,0", i, 2)
		c.state = "feed"
		out.append(c)
	return out


func _walk(a: AudioRoot, seconds: float, extra: Dictionary = {}) -> void:
	var ctx := {"walking": true, "moving": false, "bob": 0.0, "pos": Vector2.ZERO, "wet": false, "snow": 0.0}
	ctx.merge(extra, true)
	for i in int(seconds / DT):
		a.update(DT, ctx)


func _count(a: AudioRoot, n: String) -> int:
	return a.played.filter(func(e: Dictionary) -> bool: return e.name == n).size()


func test_표의_꼴() -> bool:
	var rows := CallBook.load_rows()
	eq(rows.size(), 8, "녹음을 쓰는 종")
	# 쓰지 않는 녹음은 앱에 넣지 않음(출처 화면은 켜진 것만 적음)
	var used := rows.keys().filter(func(sp: String) -> bool: return rows[sp].get("on") == true)
	used.sort()
	var files := Array(DirAccess.get_files_at("res://assets/audio/calls")).filter(func(f: String) -> bool: return f.ends_with(".wav")).map(func(f: String) -> String: return f.get_basename())
	files.sort()
	eq(files, used, "폴더의 녹음은 켜진 종의 것뿐")
	for sp in rows:
		var r: Dictionary = rows[sp]
		ok(Game.content.sp.has(sp), sp + ": 있는 이웃")
		ok(r.get("on") is bool, sp + ": on")
		eq(str(r.get("file", "")), "res://assets/audio/calls/%s.wav" % sp, sp + ": 파일 자리")
		ok(float(r.get("volume", -1)) > 0.0 and float(r.volume) <= 0.5, sp + ": 크기")
		ok(float(r.get("gap", -1)) >= 0.0, sp + ": 사이")
		ok(str(r.get("license", "")) in ["CC0", "CC BY 4.0", "CC BY 3.0"], sp + ": 쓸 수 있는 조건")
		ok(str(r.get("source", "")).begins_with("https://"), sp + ": 출처 주소")
		ok(str(r.get("license", "")) == "CC0" or str(r.get("by", "")) != "", sp + ": CC BY 는 녹음한 이를 적음")
		ok(FileAccess.file_exists(str(r.file)), sp + ": 파일이 있음")
		if FileAccess.file_exists(str(r.file)):
			ok(FileAccess.get_file_as_bytes(str(r.file)).size() <= 300000, sp + ": 300KB 아래")
	return true


func test_파일이_없거나_껐거나_표가_깨지면_조용함() -> bool:
	_book({"stork": {"file": "res://assets/audio/calls/no_such.wav"}, "swan": {"on": false}})
	var a := _rig()
	_actors(a, ["stork", "swan"])
	ok(not a.calls.has("stork") and not a.calls.has("swan"), "녹음 없음")
	_walk(a, 200.0)
	eq(a.played.size(), 0, "아무것도 안 틂")
	var f := FileAccess.open(TMP_JSON, FileAccess.WRITE)
	f.store_string("{\"calls\": [1, 2]}")
	f.close()
	eq(CallBook.load_rows().size(), 0, "꼴이 다르면 빈 표")
	CallBook.data_path = "user://no_such.json"
	eq(CallBook.load_rows().size(), 0, "표가 없으면 빈 표")
	return _done()


func test_가끔_하나씩_그_자리에서_욺() -> bool:
	_book({"stork": {}, "swan": {}})
	var a := _rig()
	var birds := _actors(a, ["stork", "swan"])
	birds[0].position = Vector3(3, 0, 1)
	birds[1].position = Vector3(-4, 0, 2)
	var at: Array[float] = []
	for i in 600:
		var n := a.played.size()
		_walk(a, 1.0)
		if a.played.size() > n:
			eq(a.played.size(), n + 1, "한꺼번에 울지 않음")
			at.append(float(i))
	ok(at.size() >= 9 and at.size() <= 22, "10분에 열 번 남짓 (%d)" % at.size())
	for i in range(1, at.size()):
		ok(at[i] - at[i - 1] >= 27.0, "사이가 27초 넘음 (%.0f)" % (at[i] - at[i - 1]))
	ok(_count(a, "stork") > 0 and _count(a, "swan") > 0, "둘 다 욺")
	for e in a.played:
		var b := birds[0] if e.name == "stork" else birds[1]
		near(e.pos.x, b.global_position.x, 1e-3, "이웃의 자리")
		near(e.vol, 0.2, 1e-6, "표의 크기")
	return _done()


func test_같은_종은_사이를_지킴() -> bool:
	_book({"stork": {"gap": 200}})
	var a := _rig()
	_actors(a, ["stork", "stork"])
	_walk(a, 190.0)
	eq(_count(a, "stork"), 1, "200초 안에는 한 번")
	_walk(a, 130.0)
	eq(_count(a, "stork"), 2, "지나면 다시")
	return _done()


func test_놀랐거나_나오는_때가_아니면_안_욺() -> bool:
	_book({"stork": {}, "hawkowl": {}})
	var a := _rig("day")
	var b := _actors(a, ["stork", "hawkowl"])
	for st in CallBook.SILENT:
		b[0].state = st
		_walk(a, 70.0)
		eq(a.played.size(), 0, st + ": 안 욺(솔부엉이는 낮이라 안 욺)")
	b[0].state = "feed"
	_walk(a, 70.0)
	ok(_count(a, "stork") > 0 and _count(a, "hawkowl") == 0, "낮에는 황새만")
	a.played.clear()
	Game.state.clock = Game.sim.phase_start("night") + 5.0
	_walk(a, 70.0)
	ok(_count(a, "hawkowl") > 0 and _count(a, "stork") == 0, "밤에는 솔부엉이만")
	return _done()


func test_쌍안경으로_보면_조금_더_자주() -> bool:
	_book({"stork": {}, "swan": {}})
	var a := _rig()
	var b := _actors(a, ["stork", "swan"])
	var n := 0
	for i in 400:
		if a.calls.pick(b, "day", 0.0, "swan", a._rng).sp == "swan":
			n += 1
	ok(n > 260 and n < 340, "보는 종이 넷에 셋쯤 (%d/400)" % n)
	return _done()


func test_소리를_끄거나_창이_떴거나_가꿀_때는_안_욺() -> bool:
	_book({"stork": {}, "crane": {}})
	var a := _rig()
	_actors(a, ["stork", "crane"])
	_walk(a, 120.0, {"quiet": true})
	eq(a.played.size(), 0, "창이 떠 있으면 안 욺")
	_walk(a, 120.0, {"walking": false})
	eq(a.played.size(), 0, "가꿀 때 안 욺")
	Game.state.settings.sound = false
	a._sync_setting()
	_walk(a, 120.0)
	eq(a.played.size(), 0, "끄면 안 욺")
	Game.state.settings.sound = true
	a._sync_setting()
	_walk(a, 120.0)
	ok(a.played.size() > 0, "켜면 욺")
	return _done()


func test_두루미와_소쩍새는_표의_한_줄로_바뀜() -> bool:
	_book({"crane": {"on": false}, "scopsowl": {"on": false}})
	var a := _rig()
	a.crane_call(Vector3.ZERO, 0.5)
	a.hoot(Vector3.ZERO, 0.22)
	eq(a.played.map(func(e: Dictionary) -> bool: return e.rec), [false, false], "끄면 합성음")
	eq(a._calls[0].stream, a.bank.stream("crane"), "합성음을 물림")
	_book({"crane": {"volume": 0.14}, "scopsowl": {"volume": 0.11}})
	a = _rig()
	a.crane_call(Vector3.ZERO, 0.5)
	a.hoot(Vector3.ZERO, 0.22)
	eq(a.played.map(func(e: Dictionary) -> bool: return e.rec), [true, true], "켜면 녹음")
	near(a.played[0].vol, 0.25, 1e-6, "두루미 경계: 표의 크기에 같은 비율")
	near(a.played[1].vol, 0.11, 1e-6, "소쩍새: 표의 크기")
	return _done()


func test_다른_울음이_끝나기_전에는_소쩍새도_기다림() -> bool:
	_book({})
	var a := _rig("night")
	Game.state.z.field.here["scopsowl"] = {"cell": "0,0"}
	a.crane_call(Vector3.ZERO, 0.28)
	a._maybe_hoot()
	eq(_count(a, "hoot"), 0, "두루미가 우는 동안 안 욺")
	_walk(a, 5.0)
	a.played.clear()
	a._clock = a._busy_until
	a._maybe_hoot()
	eq(_count(a, "hoot"), 1, "끝나고 쉰 뒤에는 욺")
	return _done()


func test_출처_줄은_쓰는_녹음마다() -> bool:
	_book({"crane": {"on": false}, "stork": {}, "swan": {"by": "", "license": "CC0"}, "heron": {"file": "res://no_such.wav"}})
	var lines := UiCredits.data().get("call_lines", PackedStringArray()) as PackedStringArray
	eq(Array(lines), ["황새, Someone. CC BY 4.0. https://example.org/stork", "큰고니. CC0. https://example.org/swan"], "켜져 있고 파일이 있는 종만")
	CallBook.data_path = REAL
	var n := 0
	for sp in CallBook.load_rows():
		if CallBook.new().has(sp):
			n += 1
	eq(CallBook.credit_lines().size(), n, "앱의 표: 녹음을 쓰는 종마다 한 줄")
	return _done()


func test_실제_화면에서_창이_뜨면_멈추고_닫으면_욺() -> bool:
	CallBook.data_path = REAL
	UiLayout.override_kind = UiLayout.PHONE
	var main: Node = add_node((load("res://main.tscn") as PackedScene).instantiate())
	await frames(2)
	Game.new_game("", "")
	Game.state.tut = {"done": true, "step": 0}
	Game.state.settings.sound = true
	Game.state.clock = Game.sim.phase_start("day") + 5.0
	Game.set_mode(Game.MODE_WALK)
	await frames(2)
	main.get_node("Modes/Walk").switch.finish()
	var a := tree.get_first_node_in_group("audio_root") as AudioRoot
	var actors := tree.get_first_node_in_group("actors_root") as ActorsRoot
	actors.clear()
	var c := actors.spawn_one("swan", "bird", "floater", "0,0", 0, 2)
	c.state = "swim"
	var ui := main.get_node("UI") as GameUi
	ui.credits.open()
	a.played.clear()
	a._next_call = 0.0
	await frames(5)
	ok(Game.sim.paused, "창이 떠 멈춤")
	eq(_count(a, "swan"), 0, "창이 떠 있는 동안 안 욺")
	ui.credits.close()
	a._next_call = 0.0
	await frames(5)
	eq(_count(a, "swan"), 1, "닫으면 큰고니가 욺")
	if _count(a, "swan") == 1:
		ok(a.played.filter(func(e: Dictionary) -> bool: return e.name == "swan")[0].rec, "앱의 녹음 파일로")
	UiLayout.override_kind = ""
	Game.set_mode(Game.MODE_TEND)
	Game.sim.paused = false
	return true
