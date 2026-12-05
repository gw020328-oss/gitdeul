class_name Tide
extends RefCounted
## 물때(바닷가). 규칙에는 물때가 없어서(웹 판 sim.js의 low_tide 소식 한 줄뿐) 그리는 쪽에서만 날과 때로 셈함.
## 읽는 것은 Game.state["day"], Game.state["clock"], Cfg.num("dayLen") 셋. 규칙을 고치지 않음.
##
## tau(단위 날) = (day - 1) + clock / dayLen. 날이 바뀔 때 tau가 이어지므로 아침에 물이 튀지 않음.
## 물높이(땅 단위) = MEAN - AMP * cos(2 PI (tau - LOW_AT) / PERIOD)
## 한 번 드나드는 데 2/3일. 이틀에 세 번. 첫날 한낮(0.4)이 썰물이라 홀수 날 한낮은 늘 썰물임(소식 low_tide와 맞음).
## 짝수 날 한낮은 밀물이고 썰물은 새벽(0.067)과 해 질 녘(0.733).
## 물높이의 가운데는 웹 판이 늘 쓰던 물높이(-0.05)와 같음.
## 해가 바뀌면 날이 1로 돌아가 위상이 한 번 어긋날 수 있음(해마다 한 번, 뜻한 설계).
##
## 쓰는 법(이웃, 땅 모두 같은 값을 읽음):
##   Tide.level(day, clock, day_len)        물높이(땅 단위)
##   Tide.level_m(...)                      물높이(미터)
##   Tide.is_low(day, clock, day_len)       썰물인가(가운데보다 낮음)
##   Tide.covers(tile_h, level)             그 높이의 땅이 물에 잠겼나
##   Tide.level_now()                       Game.state에서 읽음(Game이 없으면 첫날 한낮)

const MEAN := -0.05
const AMP := 0.065
const PERIOD := 2.0 / 3.0
const LOW_AT := 0.4
const U := 2.7  # 땅 단위 하나의 미터(Terrain.U와 같음)


static func tau(day: float, clock: float, day_len: float) -> float:
	return (day - 1.0) + clock / day_len


## 물높이(땅 단위)
static func level(day: float, clock: float, day_len: float) -> float:
	return level_at(tau(day, clock, day_len))


static func level_at(t: float) -> float:
	return MEAN - AMP * cos(TAU * (t - LOW_AT) / PERIOD)


static func level_m(day: float, clock: float, day_len: float) -> float:
	return level(day, clock, day_len) * U


## 썰물(물이 가운데보다 낮음)인가
static func is_low(day: float, clock: float, day_len: float) -> bool:
	return level(day, clock, day_len) < MEAN


## 오르는 중인가(밀물). 내리는 중이면 거짓
static func rising(day: float, clock: float, day_len: float) -> bool:
	var t := tau(day, clock, day_len)
	return sin(TAU * (t - LOW_AT) / PERIOD) > 0.0


## 높이 h(땅 단위)의 땅이 물에 잠겼나
static func covers(tile_h: float, lvl: float) -> bool:
	return tile_h < lvl


## 0(가장 낮은 썰물)에서 1(가장 높은 밀물)
static func fraction(lvl: float) -> float:
	return clampf((lvl - (MEAN - AMP)) / (2.0 * AMP), 0.0, 1.0)


static func level_now() -> float:
	var day := 1.0
	var clock := 0.4 * Cfg.num("dayLen")
	if Game.store != null and Game.state.has("day"):
		day = float(Game.state["day"])
		clock = float(Game.state.get("clock", clock))
	return level(day, clock, Cfg.num("dayLen"))
