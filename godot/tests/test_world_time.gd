extends TestCase
## 때마다의 빛깔(12월 8일 그래픽 올리기 11). 구역의 표는 그대로, LightKeys._accent 가 아침과 해 질 녘은 따뜻하게, 밤은 푸르게 밂.
## 화면 없이 값만 봄. 그림은 배포_대기/GD46_고도_화면/그래픽_올리기/11_때마다


func _warmth(c: Color) -> float:
	return c.r - c.b


func test_세기() -> bool:
	near(float(LightKeys.at(0.36)["warm"]), 0.0, 0.001, "한낮은 그대로")
	near(float(LightKeys.at(0.36)["night"]), 0.0, 0.001, "한낮은 밤 몫 없음")
	ok(float(LightKeys.at(0.74)["warm"]) > 0.9, "해 질 녘은 따뜻하게")
	ok(float(LightKeys.at(0.06)["warm"]) > 0.5, "아침도 조금")
	ok(float(LightKeys.at(0.06)["warm"]) < float(LightKeys.at(0.74)["warm"]), "아침은 해 질 녘보다 옅게")
	ok(float(LightKeys.at(0.9)["night"]) > 0.8, "밤은 푸르게")
	return true


## 네 구역 모두: 해 질 녘 지평선이 표보다 따뜻하고, 밤의 바닥 빛과 안개가 표보다 푸름
func test_네_구역() -> bool:
	var tables := {"field": FieldZone.KEYS, "stream": StreamLight.KEYS, "forest": ForestLight.KEYS, "coast": CoastZone.KEYS}
	for zid in tables:
		var ks: Array = tables[zid]
		var dusk_row: Dictionary = ks.filter(func(r): return is_equal_approx(float(r["t"]), 0.74))[0]
		var dusk := LightKeys.at(0.74, ks)
		ok(_warmth(dusk["hor"]) > _warmth(Color(dusk_row["hor"])) + 0.02, "%s: 해 질 녘 지평선이 더 따뜻함" % zid)
		ok((dusk["sun"] as Color).g > 0.7, "%s: 햇빛이 지나치게 붉지 않음" % zid)
		var night := LightKeys.at(0.9, ks)
		for key in ["amb", "fog"]:
			var raw := maxf(-_warmth(Color(ks[ks.size() - 2][key])), -_warmth(Color(ks[ks.size() - 1][key])))
			ok(-_warmth(night[key]) > raw + 0.02, "%s: 밤의 %s 가 더 푸름" % [zid, key])
	return true



func _tables() -> Dictionary:
	return {"field": FieldZone.KEYS, "stream": StreamLight.KEYS, "forest": ForestLight.KEYS, "coast": CoastZone.KEYS}


func _strip(ks: Array) -> Array:
	return ks.filter(func(r): return not r.has("acc_warm"))


## 해 질 녘 끝(0.78 마디): 네 구역 모두 마디가 있고, 0.77의 지평선이 마디 없이 섞은 것보다 덜 붉음
func test_해_질_녘_끝() -> bool:
	var tables := _tables()
	for zid in tables:
		var ks: Array = tables[zid]
		eq(ks.size() - _strip(ks).size(), 1, "%s: 해 질 녘 끝 마디 하나" % zid)
		var k := LightKeys.at(0.77, ks)
		var raw := LightKeys.at(0.77, _strip(ks))
		ok(_warmth(k["hor"]) < _warmth(raw["hor"]) - 0.03, "%s: 0.77 지평선의 붉은 기가 줄어듦 (%.3f, 마디 없이 %.3f)" % [zid, _warmth(k["hor"]), _warmth(raw["hor"])])
		ok((k["sun_dir"] as Vector3).y > 0.0, "%s: 0.77 해는 아직 지평선 위" % zid)
	return true


## 마디는 0.74와 0.82 사이만 바꿈. 낮, 해 질 녘(0.74까지), 밤(0.82부터)은 마디가 없을 때와 똑같음
func test_다른_때는_그대로() -> bool:
	var tables := _tables()
	var ts: Array = []
	for i in range(0, 38):
		ts.append(i * 0.02)
	ts.append_array([0.74, 0.82, 0.84, 0.86, 0.9, 0.95, 1.0])
	for zid in tables:
		var ks: Array = tables[zid]
		var bad := 0
		for t in ts:
			var a := LightKeys.at(t, ks)
			var b := LightKeys.at(t, _strip(ks))
			for key in b:
				var va: Variant = a[key]
				var vb: Variant = b[key]
				var same := true
				if vb is Color:
					same = (va as Color).is_equal_approx(vb)
				elif vb is Vector3:
					same = (va as Vector3).is_equal_approx(vb)
				else:
					same = absf(float(va) - float(vb)) < 1e-5
				if not same:
					bad += 1
		eq(bad, 0, "%s: 0~0.74와 0.82~1 의 빛이 그대로" % zid)
	return true
