class_name Rng
extends RefCounted
## 씨앗으로 만드는 난수(mulberry32). 웹 판 U.rng와 같은 차례가 나옴.
##   var r := Rng.new(seed)
##   r.next()        0 이상 1 미만
##   r.pick(arr)     arr[floor(next() * 길이)] (웹 판 U.pick)

var _a: int


func _init(seed: Variant = 0) -> void:
	_a = Num.to_i32(seed)


func next() -> float:
	var a := Num.i32(_a + 0x6D2B79F5)
	_a = a
	var t := Num.imul(a ^ (Num.u32(a) >> 15), 1 | a)
	t = Num.i32(Num.i32(t + Num.imul(t ^ (Num.u32(t) >> 7), 61 | t)) ^ t)
	return float(Num.u32(t ^ (Num.u32(t) >> 14))) / 4294967296.0


## 0 이상 n 미만의 정수 (웹 판 Math.floor(r() * n))
func index(n: int) -> int:
	return int(floorf(next() * n))


func pick(arr: Array) -> Variant:
	return arr[index(arr.size())]
