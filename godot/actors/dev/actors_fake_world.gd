class_name ActorsFakeWorld
extends RefCounted
## 이웃 시험용 대역 땅(G6): 반지름 30m 판, 평평한 마른땅(높이 0), 가운데에서 x 로 12m 떨어진 곳에 반지름 5m 못(높이 -0.5).
## WorldRoot 의 height_at, in_zone, tile_at, zone_radius 와 같은 이름.

const POND := Vector2(12.0, 0.0)
const POND_R := 5.0


func height_at(x: float, z: float) -> float:
	return -0.5 if Vector2(x, z).distance_to(POND) < POND_R else 0.0


func in_zone(x: float, z: float) -> bool:
	return Vector2(x, z).length() < 30.0


func tile_at(_x: float, _z: float) -> String:
	return "grass"


func zone_radius() -> float:
	return 30.0
