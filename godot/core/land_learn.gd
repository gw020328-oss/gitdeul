class_name LandLearn
extends RefCounted
## 내 땅을 배우는 예보(GD-46). 저장마다 다른 "이 땅의 성격"과, 살펴본 날로 그것을 알아 가는 셈. 노드 없음.
## 실제 자연을 새로 배우는 것이 아님: 성격은 게임이 저장마다 지어낸 치우침이고, 배우는 것은 그 치우침임. 셈은 기기 안에서만 함.
## 예보의 막대, 귀띔, 계획은 이 파일을 모름(전국 기록의 답 그대로).
##
## 성격: 이웃마다 치우침 하나(b). 오는 확률(CFG.arriveP)의 로짓에 더함. 대부분은 0 가까이, 몇만 뚜렷함.
##   풀(해당화, 갈대, 칠면초)에는 성격을 주지 않음(날마다 오고 안 오는 것처럼 들려 어색함. 12월 26일).
##   어려운 발길의 이웃과 첫 아침의 이웃(PROTECTED)은 0 아래로 내려가지 않음.
## 증거: 살펴본 날(그 구역의 이웃을 바라보거나 적거나 흔적을 찾은 날)에 이웃마다 왔는가 하나. 다음 아침에 셈에 넣음(close_day).
##   뺌: 자리를 잡아 돌아오는 날(returnP), 안내나 도구가 일부러 부른 날, 앉을 칸이 없던 날, 예보가 "모름"이던 날.
## 저장: state.land = {v, bias {종: b}, ev {종: {n [셋], k [셋]}}(그날의 예보 낮음, 보통, 높음마다 날 수와 온 날 수), day {구역: {종: [L, 0|1]}}, look {구역: 1}, told {종: 1|-1}, news {구역: {key, sp, dir}}}
##   Game이 새 판과 저장을 열 때 만듦(ensure). 이 열쇠가 없으면 모든 함수가 아무 일도 안 하므로 금본과 균형 모의는 1.1.0과 같음.
## 숫자는 data/config.json의 landLearn: on(켬), sd(치우침의 표준편차), strongShare(뚜렷한 이웃의 몫), calm(나머지의 표준편차), max(가장 큰 치우침), sure(이만큼 뚜렷해야 말함), looks(그 이웃의 살펴본 날이 이만큼 되기 전에는 말하지 않음)

const KEY := "land"
const PROTECTED := ["wfgoose"]
const STEP := 0.1

## 시험용: 1이면 켬, 0이면 끔, -1이면 설정을 따름
static var test_on := -1
static var _priors := {}


static func cfg() -> Dictionary:
	return Cfg.d().get("landLearn", {})


static func on() -> bool:
	if test_on >= 0:
		return test_on == 1
	return Num.truthy(cfg().get("on"))


## 스위치가 켜져 있고 이 저장에 성격이 있는가
static func active(state: Dictionary) -> bool:
	return on() and state.get(KEY) is Dictionary and state[KEY].get("bias") is Dictionary


## 땅의 성격을 갖는 이웃인가(풀은 아님)
static func has_bias(sp: Dictionary) -> bool:
	return sp.kind != "plant"


static func _protected(sp: Dictionary) -> bool:
	return sp.tier == "hard" or sp.id in PROTECTED


# ---------------------------------------------------------------- 성격

## 뚜렷한 이웃의 표준편차: 모두를 섞은 표준편차가 sd가 되게
static func strong_sd() -> float:
	var c := cfg()
	var q := float(c.strongShare)
	return sqrt(maxf(0.0, (pow(float(c.sd), 2) - (1.0 - q) * pow(float(c.calm), 2)) / q))


## 성격이 없으면 만듦. 있으면 빠진 이웃만 채움. land_seed가 음수면 아무 씨앗. 새로 만들었으면 true. 저장은 부르는 쪽이 함
static func ensure(state: Dictionary, content: Content, land_seed: int = -1) -> bool:
	if not on():
		return false
	var fresh := not (state.get(KEY) is Dictionary and state[KEY].get("bias") is Dictionary)
	if fresh:
		state[KEY] = {"v": 1, "bias": {}, "ev": {}, "day": {}, "look": {}, "told": {}, "news": {}}
	var bias: Dictionary = state[KEY].bias
	var r := RandomNumberGenerator.new()
	if land_seed >= 0:
		r.seed = land_seed
	else:
		r.randomize()
	var c := cfg()
	var wide := strong_sd()
	for sp in content.allsp:
		var strong := r.randf() < float(c.strongShare)
		var b := clampf(r.randfn(0.0, wide if strong else float(c.calm)), -float(c.max), float(c.max))
		if has_bias(sp) and not bias.has(sp.id):
			bias[sp.id] = snappedf(maxf(0.0, b) if _protected(sp) else b, 0.001)
	return fresh


static func bias_of(state: Dictionary, sp_id: String) -> float:
	return float(state[KEY].bias.get(sp_id, 0.0)) if active(state) else 0.0


## 확률 p의 로짓에 b를 더한 확률
static func shift(p: float, b: float) -> float:
	if b == 0.0 or p <= 0.0 or p >= 1.0:
		return p
	return 1.0 / (1.0 + (1.0 - p) / p * exp(-b))


# ---------------------------------------------------------------- 증거

## 아침에 그 구역의 이웃을 정하기 앞서 그날 칸을 비움
static func begin_zone(state: Dictionary, zone_id: String) -> void:
	if active(state):
		state[KEY].day[zone_id] = {}
		state[KEY].look.erase(zone_id)


static func note(state: Dictionary, zone_id: String, sp_id: String, L: int, came: bool) -> void:
	if active(state):
		state[KEY].day[zone_id][sp_id] = [L, 1 if came else 0]


## 일부러 부른 이웃은 그날의 증거에서 뺌
static func drop(state: Dictionary, zone_id: String, sp_id: String) -> void:
	if active(state) and state[KEY].day.has(zone_id):
		state[KEY].day[zone_id].erase(sp_id)


## 그 구역을 오늘 살펴봄
static func looked(state: Dictionary, zone_id: String) -> void:
	if active(state):
		state[KEY].look[zone_id] = 1


## 하루를 닫음: 살펴본 구역의 그날을 증거에 더하고 그날 칸을 비움
static func close_day(state: Dictionary) -> void:
	if not active(state):
		return
	var d: Dictionary = state[KEY]
	for zid in d.look:
		var today: Dictionary = d.day.get(zid, {})
		for id in today:
			if not d.ev.has(id):
				d.ev[id] = {"n": [0, 0, 0], "k": [0, 0, 0]}
			var L := int(today[id][0])
			d.ev[id].n[L] += 1
			d.ev[id].k[L] += int(today[id][1])
	d.day = {}
	d.look = {}


## 살펴본 날 수와 그 가운데 온 날 수
static func tally(state: Dictionary, sp_id: String) -> Dictionary:
	var out := {"n": 0, "k": 0}
	if active(state) and state[KEY].ev.has(sp_id):
		for L in 3:
			out.n += int(state[KEY].ev[sp_id].n[L])
			out.k += int(state[KEY].ev[sp_id].k[L])
	return out


# ---------------------------------------------------------------- 배우기

## 치우침의 출발점: 성격을 짓는 법과 같은 섞임을 격자에. 지켜 주는 이웃은 0 아래의 몫이 모두 0에 모임
static func _prior(guard: bool) -> PackedFloat64Array:
	var c := cfg()
	var key := str([guard, c.sd, c.strongShare, c.calm, c.max])
	if _priors.has(key):
		return _priors[key]
	var q := float(c.strongShare)
	var wide := strong_sd()
	var calm := float(c.calm)
	var half := roundi(float(c.max) / STEP)
	var w := PackedFloat64Array()
	w.resize(half * 2 + 1)
	var sum := 0.0
	for i in w.size():
		var b := (i - half) * STEP
		w[i] = q / wide * exp(-0.5 * pow(b / wide, 2)) + (1.0 - q) / calm * exp(-0.5 * pow(b / calm, 2))
		sum += w[i]
	for i in w.size():
		w[i] /= sum
	if guard:
		for i in half:
			w[half] += w[i]
			w[i] = 0.0
	_priors[key] = w
	return w


## 살펴본 날로 고친 치우침의 짐작(격자의 몫). 격자의 가운데가 0, 한 칸이 STEP
static func posterior(state: Dictionary, sp: Dictionary) -> PackedFloat64Array:
	var w := _prior(_protected(sp)).duplicate()
	var e = state[KEY].ev.get(sp.id) if active(state) else null
	if e == null:
		return w
	var half := (w.size() - 1) / 2
	var sum := 0.0
	for i in w.size():
		if w[i] == 0.0:
			continue
		for L in 3:
			var n := int(e.n[L])
			if n > 0:
				var p := shift(float(Cfg.d().arriveP[sp.tier][L]), (i - half) * STEP)
				var k := int(e.k[L])
				w[i] *= pow(p, k) * pow(1.0 - p, n - k)
		sum += w[i]
	for i in w.size():
		w[i] /= sum
	return w


## 예보의 단계 L에서 오는 확률을 배운 만큼 고친 값. 살펴본 날이 없으면 예보의 값 그대로. 화면에는 쓰지 않고 시험과 모의가 씀
static func learned_p(state: Dictionary, sp: Dictionary, L: int) -> float:
	var p0 := float(Cfg.d().arriveP[sp.tier][L])
	if int(tally(state, sp.id).n) == 0:
		return p0
	var w := posterior(state, sp)
	var half := (w.size() - 1) / 2
	var out := 0.0
	for i in w.size():
		out += w[i] * shift(p0, (i - half) * STEP)
	return out


## 이 땅에서 유난한 이웃인가: {dir 1 자주, -1 드묾, 0 아직 모름, sure 그 방향일 확률, n, k}
static func said(state: Dictionary, sp: Dictionary) -> Dictionary:
	var t := tally(state, sp.id)
	var out := {"dir": 0, "sure": 0.0, "n": t.n, "k": t.k}
	if int(t.n) < maxi(1, int(cfg().looks)):
		return out
	var w := posterior(state, sp)
	var half := (w.size() - 1) / 2
	var up := 0.0
	var down := 0.0
	for i in half:
		down += w[i]
		up += w[half + 1 + i]
	# 가운데 칸은 0의 둘레라 두 쪽에 반씩. 지켜 주는 이웃의 가운데는 딱 0인 몫이라 어느 쪽도 아님
	if not _protected(sp):
		up += w[half] * 0.5
		down += w[half] * 0.5
	out.sure = maxf(up, down)
	if out.sure >= float(cfg().sure):
		out.dir = 1 if up > down else -1
	# 자리를 잡은 이웃은 날마다 돌아오므로 드물다고 말하지 않음
	if out.dir < 0 and float(state.comfort.get(sp.id, 0)) >= float(Cfg.d().comfort.stay):
		out.dir = 0
	return out


# ---------------------------------------------------------------- 화면의 글(모두 그림/land_learn/글_목록.md에 있음)

static func mark_text(dir: int) -> String:
	return "이 땅엔 자주" if dir > 0 else "이 땅엔 드물게"


static func mark_tip(dir: int) -> String:
	return "내가 살펴보니 이 땅에는 예보보다 " + ("자주" if dir > 0 else "드물게") + " 와요"


## 까닭 보기의 한 줄. 아직 뚜렷하지 않으면 ""
static func why_line(state: Dictionary, sp: Dictionary) -> String:
	var s := said(state, sp)
	if s.dir == 0:
		return ""
	var head := "내가 살펴본 %d일 " % s.n
	if s.k == 0:
		head += "동안 한 번도 오지 않았어요."
	else:
		head += "가운데 %d일 왔어요." % s.k
	return head + " 이 땅에는 예보보다 " + ("자주" if s.dir > 0 else "드물게") + " 오는 편이에요."


## 까닭 보기, 이 구역의 예보 아래 줄들: 이 땅의 성격을 모아 보임. 꺼져 있으면 빈 목록
static func zone_lines(state: Dictionary, species: Array) -> Array:
	if not active(state):
		return []
	var often := []
	var rare := []
	for sp in species:
		if sp.stub:
			continue
		var dir := int(said(state, sp).dir)
		if dir > 0:
			often.append(sp.name)
		elif dir < 0:
			rare.append(sp.name)
	if often.is_empty() and rare.is_empty():
		return ["걸으며 이웃을 살펴본 날이 쌓이면, 이 땅에 누가 유난히 자주 오는지 알게 돼요."]
	var out := []
	if not often.is_empty():
		out.append("내 땅에 자주 오는 이웃: " + ", ".join(PackedStringArray(often)))
	if not rare.is_empty():
		out.append("내 땅에 드물게 오는 이웃: " + ", ".join(PackedStringArray(rare)))
	out.append("'이 땅엔' 표시는 이 보호구역에서 내가 살펴본 날로만 붙어요. 예보의 막대는 그대로예요.")
	return out


## 오늘의 소식 한 줄. 그 구역에서 처음 뚜렷해진 이웃 하나(하루에 하나). 없으면 "". 말한 이웃은 다시 말하지 않음
static func news_line(state: Dictionary, z: Dictionary) -> String:
	if not active(state):
		return ""
	var d: Dictionary = state[KEY]
	var key := Num.js_str(state.year) + "-" + Num.js_str(state.day)
	var had = d.news.get(z.id)
	if not (had is Dictionary and had.key == key):
		had = null
		var best := 0.0
		for sp in z.species:
			if sp.stub:
				continue
			var s := said(state, sp)
			if s.dir != 0 and int(d.told.get(sp.id, 0)) != s.dir and s.sure > best:
				best = s.sure
				had = {"key": key, "sp": sp.id, "dir": s.dir}
		if had == null:
			return ""
		d.news[z.id] = had
		d.told[had.sp] = had.dir
	for sp in z.species:
		if sp.id == had.sp:
			return "이 땅은 " + Text.josa(sp.name, "이/가") + (" 유난히 자주" if int(had.dir) > 0 else " 드물게") + " 찾는 곳이에요."
	return ""
