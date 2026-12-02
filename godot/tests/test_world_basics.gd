extends TestCase
## 땅의 셈 바탕(G2): 잡음과 난수가 웹 판과 같은 값을 내는지, 육각 셈, 대역, 하루의 빛.
## 기준 값은 웹 판 util.js 를 node 로 돌려 얻은 것(12월 2일).


func test_난수와_글자_해시() -> bool:
	eq(WorldNoise.hash_str("3,-2"), 8027717, "hashStr 3,-2")
	eq(WorldNoise.hash_str("-1,0"), 7853743, "hashStr -1,0")
	var r := WorldNoise.NoiseRng.new(WorldNoise.hash_str("3,-2") * 31 + 5)
	near(r.next(), 0.998903932050, 1e-11, "첫째")
	near(r.next(), 0.841673518997, 1e-11, "둘째")
	near(r.next(), 0.316393356537, 1e-11, "셋째")
	return true


func test_잡음() -> bool:
	near(WorldNoise.fbm(1.3, -2.7), 0.486315281780, 1e-9, "fbm 하나")
	near(WorldNoise.fbm(-4.1, 0.25), 0.343943911244, 1e-9, "fbm 둘")
	eq(WorldNoise.sstep(0.0, 1.0, 0.5), 0.5, "sstep 가운데")
	eq(WorldNoise.sstep(0.0, 1.0, -3.0), 0.0, "sstep 아래")
	return true


func test_육각() -> bool:
	eq(WorldHex.disk(3).size(), 37, "세 겹이면 37칸")
	eq(WorldHex.ring(2)[0], Vector2i(-2, 2), "겹의 첫 칸(웹 판과 같은 차례)")
	for p in WorldHex.disk(4):
		var c := WorldHex.center(p.x, p.y)
		eq(WorldHex.at(c.x, c.y), p, "가운데 점이 그 칸 %s" % p)
	eq(WorldHex.neighbors("0,0").size(), 6, "이웃 여섯")
	eq(WorldHex.parse("-3,2"), Vector2i(-3, 2), "열쇠 읽기")
	return true


func test_대역의_처음_땅() -> bool:
	var t := WorldContentStub.start_tiles("field")
	eq(t.size(), 37, "37칸")
	eq(t["3,-3"], "house", "집")
	eq(t["0,0"], "paddy", "가운데 논")
	eq(t["3,0"], "grass", "나머지는 바탕(풀밭)")
	ok(WorldContentStub.look("없는칸").has("h"), "모르는 칸도 생김새가 있음")
	return true


func test_하루의_빛() -> bool:
	var prev: Dictionary = LightKeys.at(0.0)
	for i in range(1, 101):
		var k := LightKeys.at(i / 100.0)
		var d: Vector3 = k["sun_dir"]
		near(d.length(), 1.0, 1e-5, "해 방향은 단위 벡터")
		ok(k["el"] <= 0.56, "해가 낮게 듦 %d" % i)
		prev = k
	# 해 질 녘의 햇빛이 웹 판(1, 0.5, 0.28)만큼 붉지 않음: 초록 몫이 0.7 넘음
	var dusk := LightKeys.at(0.74)
	ok((dusk["sun"] as Color).g > 0.7, "해 질 녘이 지나치게 붉지 않음")
	# 밤은 낮보다 어둡고 별이 뜸
	ok(LightKeys.at(0.9)["sun_energy"] < LightKeys.at(0.36)["sun_energy"] * 0.5, "밤은 어두움")
	ok(LightKeys.at(0.9)["stars"] > 0.5, "밤의 별")
	return true
