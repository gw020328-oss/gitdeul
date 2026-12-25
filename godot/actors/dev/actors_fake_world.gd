class_name ActorsFakeWorld
extends RefCounted
## 이웃 시험용 대역 땅(G6): 반지름 30m 판, 평평한 마른땅(높이 0), 가운데에서 x 로 12m 떨어진 곳에 반지름 5m 못(높이 -0.5).
## WorldRoot 의 height_at, in_zone, tile_at, zone_radius 와 같은 이름.

const POND := Vector2(12.0, 0.0)
const POND_R := 5.0
## 냇가: x 가 -22 ~ -17 인 띠. 가운데(-19.5)가 가장 깊은 소(-0.6m), 가장자리는 얕은 여울(-0.2m)
const STREAM_X := Vector2(-22.0, -17.0)
## 나무 위에 앉는 자리(칸 열쇠 -> Vector3 들). 숲의 시험이 씀
var scatter := FakeScatter.new()


class FakeScatter:
	extends RefCounted
	var perches := {"0,0": [Vector3(3, 6, 3), Vector3(-4, 7, 2), Vector3(5, 5, -4), Vector3(-3, 6, -5)]}
	var clings := {}  # 줄기에 매달릴 자리(칸 열쇠 -> Transform3D 들). 비면 하늘다람쥐도 가지에 앉음


func height_at(x: float, z: float) -> float:
	if x > STREAM_X.x and x < STREAM_X.y:
		var u := absf(x - (STREAM_X.x + STREAM_X.y) / 2.0) / ((STREAM_X.y - STREAM_X.x) / 2.0)  # 0 가운데 ~ 1 가장자리
		return lerpf(-0.6, -0.2, u)
	if z > 18.0 and x > -16.0:
		return -0.02 - 0.03 * (z - 18.0)  # 갯벌: 완만히 내려가 z 25 쯤부터 바다(물)
	return -0.5 if Vector2(x, z).distance_to(POND) < POND_R else 0.0


func in_zone(x: float, z: float) -> bool:
	return Vector2(x, z).length() < 30.0


func tile_at(_x: float, _z: float) -> String:
	return "grass"


func zone_radius() -> float:
	return 30.0
