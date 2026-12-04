extends TestCase
## AI 패널의 귀띔(hint) 셈이 한 장면(16ms)을 넘는지 재고, 넘으면 따로 도는 길(Game.request_explain)이 실제로 돌아
## 같은 글을 내는지 봄(끝 기준 5, 설계 10장). 잰 값은 출력에 찍힘.

const FRAME_MS := 16.0


func _field_board() -> Dictionary:
	# 겨울 들녘의 처음 판(논 15, 숲 7, 집 1, 풀밭 14)
	Game.store.reset()
	return Game.rules.counts("field")


func test_귀띔_시간_재기() -> bool:
	var n := _field_board()
	var fm: FieldModel = Game.rules.fm
	var times := PackedStringArray()
	var worst := 0.0
	for id in ["crane", "stork", "swan"]:
		fm.clear_cache()
		var t0 := Time.get_ticks_usec()
		fm.hint(id, n)
		var hint_ms := (Time.get_ticks_usec() - t0) / 1000.0
		fm.clear_cache()
		t0 = Time.get_ticks_usec()
		Game.rules.explain("field", id, n)
		var ex_ms := (Time.get_ticks_usec() - t0) / 1000.0
		t0 = Time.get_ticks_usec()
		Game.rules.explain("field", id, n)
		var again_ms := (Time.get_ticks_usec() - t0) / 1000.0
		worst = maxf(worst, ex_ms)
		times.append("%s 귀띔 %.1fms, 설명 처음 %.1fms, 기억한 뒤 %.2fms" % [id, hint_ms, ex_ms, again_ms])
		ok(again_ms < FRAME_MS, id + ": 기억한 답은 한 장면 안")
	print("  잰 값(들녘 처음 판): ", "; ".join(times))
	print("  한 장면(%.0fms)을 %s" % [FRAME_MS, "넘음: 따로 돌림" if worst > FRAME_MS else "넘지 않음"])
	return true


func test_따로_도는_설명() -> bool:
	var n := _field_board()
	var fm: FieldModel = Game.rules.fm
	fm.clear_cache()
	var want := Game.rules.explain("field", "crane", n)
	fm.clear_cache()
	var got := {}
	var busy := [false]
	var on_ready := func(z, id, text):
		got[id] = text
	var on_busy := func(z, id):
		busy[0] = true
	Game.explain_ready.connect(on_ready)
	Game.explain_busy.connect(on_busy)
	var t0 := Time.get_ticks_usec()
	Game.request_explain("field", "crane")
	var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
	ok(busy[0], "기억한 답이 없으면 먼저 '살펴보는 중'을 알림")
	ok(Game.explain_pending(), "따로 도는 일이 걸려 있음")
	ok(call_ms < FRAME_MS, "부르는 쪽은 한 장면 안에 돌아옴(%.2fms)" % call_ms)
	var frames_waited := 0
	while not got.has("crane") and frames_waited < 600:
		await frames(1)
		frames_waited += 1
	var wait_ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("  따로 돌린 설명: 부르기 %.2fms, 답까지 %d장면 %.1fms" % [call_ms, frames_waited, wait_ms])
	eq(got.get("crane", ""), want, "따로 셈한 글이 바로 셈한 글과 같음")
	# 같은 판을 다시 청하면 곧바로 답함
	got.clear()
	busy[0] = false
	Game.request_explain("field", "crane")
	ok(got.has("crane") and not busy[0], "기억한 답은 곧바로")
	Game.explain_ready.disconnect(on_ready)
	Game.explain_busy.disconnect(on_busy)
	return true
