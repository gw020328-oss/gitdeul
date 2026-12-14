extends TestCase
## 소리 틀기(G6): 설정에서 끄면 안 나고, 이웃이 없으면 울음이 안 나고, 두루미가 경계하면 그 자리에서 울고(5초에 한 번),
## 걸을 때만 발소리가 나고, 가꿀 때 칸을 바꾸면 톡 소리가 남. 소리를 실제로 틀지는 않음(화면 없는 실행은 소리가 안 남. 어느 소리를 틀려 했는지 기록을 봄).

const DT := 1.0 / 30.0


func _rig() -> AudioRoot:
	Game.new_game("", "")
	Game.state.settings.sound = true
	var a := AudioRoot.new()
	add_node(a)
	return a


func _walk(a: AudioRoot, seconds: float, moving: bool, bob_per_sec: float, extra: Dictionary = {}) -> void:
	var bob := 0.0
	for i in int(seconds / DT):
		bob += bob_per_sec * DT
		var ctx := {"walking": true, "moving": moving, "bob": bob, "pos": Vector2.ZERO, "wet": false, "snow": 0.0}
		ctx.merge(extra, true)
		a.update(DT, ctx)


func _names(a: AudioRoot) -> Array:
	return a.played.map(func(e: Dictionary) -> String: return e.name)


func test_만들어지고_버스가_섬() -> bool:
	var a := _rig()
	ok(a.bank != null and a.bank.names().size() == 17, "소리 열일곱(냇가 물 발소리 셋 더함)")
	for n in [AudioRoot.MASTER_BUS, AudioRoot.WIND_BUS, AudioRoot.SFX_BUS]:
		ok(AudioServer.get_bus_index(n) >= 0, "버스 %s" % n)
	near(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(AudioRoot.MASTER_BUS)), 0.9, 1e-4, "전체 크기 0.9(웹 판)")
	eq(AudioServer.get_bus_send(AudioServer.get_bus_index(AudioRoot.WIND_BUS)), AudioRoot.MASTER_BUS, "바람은 전체로 보냄")
	ok(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(AudioRoot.WIND_BUS)) == 1, "바람 버스의 저역 필터")
	return true


func test_설정에서_끄면_아무것도_안_남() -> bool:
	var a := _rig()
	Game.state.settings.sound = false
	a._process(DT)
	ok(not a.enabled, "꺼짐")
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioRoot.MASTER_BUS)), "전체 버스가 소거")
	_walk(a, 3.0, true, 14.0)
	a.footstep(false, 0.0)
	a.tick()
	a.shutter()
	ok(not a.crane_call(Vector3(5, 1, 5), 0.5), "울음도 안 함")
	a.hoot(Vector3.ZERO, 0.2)
	eq(a.played.size(), 0, "끄면 틀려는 소리가 하나도 없음")
	Game.state.settings.sound = true
	a._process(DT)
	ok(a.enabled and not AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioRoot.MASTER_BUS)), "다시 켜면 돌아옴")
	a.footstep(false, 0.0)
	eq(a.played.size(), 1, "켜면 남")
	return true


func test_두루미가_경계하면_그_자리에서_울고_5초에_한_번() -> bool:
	var a := _rig()
	var pos := Vector3(7, 0.5, -3)
	ok(a.crane_call(pos, 0.5), "첫 울음")
	var e: Dictionary = a.played[-1]
	eq(e.name, "crane", "두루미 울음")
	eq(e.pos, pos, "이웃의 자리")
	near(float(e.vol), 0.5, 1e-9, "경계했을 때 크기 0.5")
	ok(not a.crane_call(pos, 0.5), "바로 또 울지 않음")
	a.update(4.0, {"walking": false})
	ok(not a.crane_call(pos, 0.5), "4초 뒤에도 안 움")
	a.update(1.5, {"walking": false})
	ok(a.crane_call(pos, 0.5), "5초가 지나면 다시 움")
	return true


func test_이웃이_경계하는_신호를_받아_울음() -> bool:
	var a := _rig()
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	a._process(DT)  # 이웃 뿌리를 찾아 신호를 이음
	var c := root.spawn_one("crane", "bird", "walker", "0,0", 1, 2)
	c.p = Vector2(2, 0)
	c.state = "feed"
	c.t = 100.0
	var P := {"on": true, "x": 5.0, "z": 0.0, "still": 0.0, "fast": false, "hide": false, "k": 1.0}
	c.tick(DT, P)  # 3.6m 안이 아님: 거리 3m
	eq(c.state, "alert", "경계")
	var calls := _names(a).filter(func(n: String) -> bool: return n == "crane")
	eq(calls.size(), 1, "경계하면 두루미가 욺")
	var e: Dictionary = a.played[-1]
	near(float(e.pos.x), 2.0, 1e-3, "이웃의 자리에서 남(x)")
	for i in 5:
		c.tick(DT, P)
	eq(_names(a).filter(func(n: String) -> bool: return n == "crane").size(), 1, "경계가 이어져도 한 번만")
	# 황새가 경계해도 두루미 울음이 아님
	var s := root.spawn_one("stork", "bird", "walker", "0,0", 0, 2)
	s.p = Vector2(-6, 0)
	s.state = "feed"
	s.t = 100.0
	a.update(6.0, {"walking": false})
	s.tick(DT, {"on": true, "x": -3.5, "z": 0.0, "still": 0.0, "fast": false, "hide": false, "k": 1.0})
	eq(s.state, "alert", "황새 경계")
	eq(_names(a).filter(func(n: String) -> bool: return n == "crane").size(), 1, "황새는 두루미 울음을 내지 않음")
	return true


func test_이웃이_없으면_가끔_울음이_안_남() -> bool:
	var a := _rig()
	_walk(a, 80.0, false, 0.0)  # 가끔 우는 때(14초, 그 뒤 28~58초)가 여러 번 지남
	eq(_names(a).filter(func(n: String) -> bool: return n == "crane").size(), 0, "두루미가 없으면 울음이 안 남")
	return true


func test_가만한_두루미가_가끔_욺() -> bool:
	var a := _rig()
	var root := ActorsRoot.new()
	root.anim_enabled = false
	root.throttle = false
	root.land = ActorLand.new(ActorsFakeWorld.new())
	add_node(root)
	a._process(DT)
	var c := root.spawn_one("crane", "bird", "walker", "0,0", 0, 2)
	c.state = "feed"
	_walk(a, 80.0, false, 0.0)
	var n := _names(a).filter(func(x: String) -> bool: return x == "crane").size()
	ok(n >= 1 and n <= 3, "80초 동안 한두 번 욺 (%d번)" % n)
	for e in a.played:
		if e.name == "crane":
			near(float(e.vol), 0.28, 1e-9, "가끔 울 때 크기 0.28")
	# 경계 중인 두루미는 가끔 울지 않음
	a.played.clear()
	c.state = "alert"
	_walk(a, 80.0, false, 0.0)
	eq(_names(a).filter(func(x: String) -> bool: return x == "crane").size(), 0, "경계 중이면 가끔 울지 않음")
	return true


func test_걸을_때만_발소리가_남() -> bool:
	var a := _rig()
	# 걷는 화면이 아니면 안 남
	for i in 60:
		a.update(DT, {"walking": false, "moving": true, "bob": i * 1.0})
	eq(a.played.size(), 0, "걷는 화면이 아니면 발소리 없음")
	# 걷는 중: bob 가 π 를 넘을 때마다 한 번. 7 라디안/초(걷기)로 3초면 21 라디안 = 6걸음
	_walk(a, 3.0, true, 7.0)
	var steps := _names(a).filter(func(n: String) -> bool: return n.begins_with("foot_"))
	ok(steps.size() >= 6 and steps.size() <= 7, "3초 걸으면 6걸음쯤 (%d)" % steps.size())
	# 서 있으면 안 남
	a.played.clear()
	_walk(a, 3.0, false, 7.0)
	eq(a.played.size(), 0, "서 있으면 발소리 없음")
	# 뛰면(11 라디안/초) 더 자주
	a.played.clear()
	_walk(a, 3.0, true, 11.0)
	ok(a.played.size() >= 10, "뛰면 걸음이 잦음 (%d)" % a.played.size())
	return true


func test_땅에_따라_발소리가_다름() -> bool:
	var a := _rig()
	a.played.clear()
	_walk(a, 1.0, true, 7.0, {"wet": true})
	ok(a.played.size() > 0 and (a.played[0].name as String).begins_with("foot_wet"), "얕은 물")
	a.played.clear()
	_walk(a, 1.0, true, 7.0, {"snow": 0.8})
	ok(a.played.size() > 0 and (a.played[0].name as String).begins_with("foot_snow"), "눈")
	a.played.clear()
	_walk(a, 1.0, true, 7.0, {"snow": 0.2})
	ok(a.played.size() > 0 and (a.played[0].name as String).begins_with("foot_dry"), "마른땅")
	return true


func test_바람은_걸을_때_더_크고_가꿀_때_작음() -> bool:
	var a := _rig()
	for i in 600:
		a.update(DT, {"walking": false})
	var tend := a.wind_gain
	for i in 600:
		a.update(DT, {"walking": true, "moving": false})
	var walk := a.wind_gain
	ok(tend >= 0.04 and tend <= 0.04 + 0.11 * 0.4 + 0.001, "가꿀 때 0.04~0.084 (%.3f)" % tend)
	ok(walk >= 0.1 and walk <= 0.21 + 0.001, "걸을 때 0.1~0.21 (%.3f)" % walk)
	ok(walk > tend, "걸을 때가 더 큼")
	ok(a.wind_cutoff >= 300.0 and a.wind_cutoff <= 720.0, "저역 필터 300~720Hz (%.0f)" % a.wind_cutoff)
	near(AudioServer.get_bus_effect(AudioServer.get_bus_index(AudioRoot.WIND_BUS), 0).cutoff_hz, a.wind_cutoff, 1e-3, "필터에 감")
	return true


func test_칸을_바꾸면_가꾸는_화면에서만_톡() -> bool:
	var a := _rig()
	Game.set_mode(Game.MODE_TEND)
	Bus.land.emit("field", PackedStringArray(["0,0"]), false)
	eq(_names(a), ["tick"], "가꾸는 화면에서 칸을 바꾸면 톡")
	a.played.clear()
	Bus.land.emit("field", PackedStringArray(), true)
	eq(a.played.size(), 0, "판을 새로 열 때(all)는 안 남")
	Game.set_mode(Game.MODE_WALK)
	Bus.land.emit("field", PackedStringArray(["0,0"]), false)
	eq(a.played.size(), 0, "걷는 화면에서는 안 남")
	Game.set_mode(Game.MODE_TEND)
	Bus.photo.emit({})
	eq(_names(a), ["shutter"], "사진을 찍으면 찰칵")
	return true


func test_밤에_소쩍새가_있을_때만_욺() -> bool:
	var a := _rig()
	Game.state.clock = Game.sim.phase_start("night") + 5.0
	_walk(a, 40.0, false, 0.0)
	eq(_names(a).filter(func(n: String) -> bool: return n == "hoot").size(), 0, "소쩍새가 없으면 안 욺")
	Game.state.z.field.here["scopsowl"] = {"cell": "0,0"}
	a.played.clear()
	_walk(a, 40.0, false, 0.0)
	var n := _names(a).filter(func(x: String) -> bool: return x == "hoot").size()
	ok(n >= 2, "밤에 소쩍새가 있으면 욺 (%d번)" % n)
	Game.state.clock = Game.sim.phase_start("day") + 5.0
	a.played.clear()
	_walk(a, 40.0, false, 0.0)
	eq(_names(a).filter(func(x: String) -> bool: return x == "hoot").size(), 0, "낮에는 안 욺")
	return true


func test_냇가의_물에서는_물을_가르는_발소리() -> bool:
	var a := _rig()
	a.played.clear()
	_walk(a, 1.0, true, 6.0, {"wet": true, "stream": true})
	var names := _names(a).filter(func(n: String) -> bool: return n.begins_with("foot_"))
	ok(names.size() > 0 and names.all(func(n: String) -> bool: return n.begins_with("foot_splash_")), "냇가 물 위 발소리는 splash %s" % [names])
	a.played.clear()
	_walk(a, 1.0, true, 6.0, {"wet": true, "stream": false})
	names = _names(a).filter(func(n: String) -> bool: return n.begins_with("foot_"))
	ok(names.size() > 0 and names.all(func(n: String) -> bool: return n.begins_with("foot_wet_")), "다른 구역의 물은 그대로 wet")
	var bank := SoundBank.new()
	for v in SoundBank.FOOT_VARIANTS:
		var nm := "foot_splash_%d" % v
		ok(bank.peak(nm) < 0.9 and bank.peak(nm) > 0.05, "%s 크기 알맞음 (%.2f)" % [nm, bank.peak(nm)])
		ok(bank.seconds(nm) > 0.2, "%s 길이" % nm)
	return true
