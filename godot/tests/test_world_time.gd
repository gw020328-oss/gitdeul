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


## 들녘 해 질 녘 끝(0.78 마디, 시안): 붉은 연보라 대신 푸른 보라. 따뜻하게 미는 세기를 그 마디에서 줄임
func test_해_질_녘_끝() -> bool:
	var k := LightKeys.at(0.77, FieldZone.KEYS)
	var hor: Color = k["hor"]
	ok(hor.b > hor.r, "0.77 지평선이 푸른 쪽 (%s)" % hor.to_html(false))
	ok(float(k["warm"]) < 0.5, "따뜻하게 미는 세기가 줄어듦 (%.2f)" % float(k["warm"]))
	ok((LightKeys.at(0.77, FieldZone.KEYS)["sun_dir"] as Vector3).y > 0.0, "해는 아직 지평선 위")
	var other := LightKeys.at(0.77, StreamLight.KEYS)
	near(float(other["acc_warm"]), 1.0, 0.0001, "다른 구역은 그대로")
	return true
