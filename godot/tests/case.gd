class_name TestCase
extends RefCounted
## 시험 파일의 바탕. tests/ 아래 test_*.gd는 모두 이것을 extends 함.
##
## 쓰는 법
##   extends TestCase
##   func test_더하기() -> bool:
##       eq(1 + 1, 2, "하나 더하기 하나")
##       return true            # 끝까지 왔다는 표시. 빠지면 실패로 셈
##
## - test_로 시작하는 함수만 돎. 적힌 차례대로
## - 함수는 -> bool로 쓰고 마지막 줄에 return true. 중간에 실행 오류가 나면 고도가 함수를 멈추고
##   true가 아닌 값을 돌려주므로 달리개가 실패로 셈
## - await를 써도 됨(장면 몇 개 기다리기: await frames(3))
## - 나무에 붙인 노드는 add_node로 붙이면 함수가 끝난 뒤 달리개가 지움
## - assert()는 쓰지 않음. 실패하면 달리개가 멈춰 끝나지 않음

## 달리개가 넣어 줌
var tree: SceneTree
var passed := 0
var failed := 0
## 이 운영체제나 환경에서 돌릴 수 없어 건너뛴 시험 수(run.gd가 결과 줄 맨 끝에 덧붙임)
var skipped := 0
var current := ""
var _nodes: Array[Node] = []


func ok(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("  FAIL %s: %s" % [current, label])


func eq(actual: Variant, expected: Variant, label: String) -> void:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	# 정수와 실수는 값으로 견줌(JSON에서 읽은 수는 모두 실수가 됨)
	if not same and typeof(actual) in [TYPE_INT, TYPE_FLOAT] and typeof(expected) in [TYPE_INT, TYPE_FLOAT]:
		same = float(actual) == float(expected)
	if same:
		passed += 1
	else:
		failed += 1
		printerr("  FAIL %s: %s. 바란 값 %s, 나온 값 %s" % [current, label, var_to_str(expected), var_to_str(actual)])


func near(actual: float, expected: float, eps: float, label: String) -> void:
	if absf(actual - expected) <= eps:
		passed += 1
	else:
		failed += 1
		printerr("  FAIL %s: %s. 바란 값 %s(±%s), 나온 값 %s" % [current, label, expected, eps, actual])


## 이 환경에서 못 도는 시험을 건너뜀(실패가 아님). 시험 함수에서 이 줄을 부르고 return true
func skip(why: String) -> void:
	skipped += 1
	print("  건너뜀: %s: %s" % [current, why])


func fail(label: String) -> void:
	ok(false, label)


## 나무의 root에 붙이고 돌려줌. 함수가 끝나면 달리개가 지움
func add_node(n: Node) -> Node:
	tree.root.add_child(n)
	_nodes.append(n)
	return n


func frames(n: int = 1) -> void:
	for i in n:
		await tree.process_frame


## 달리개가 부름
func _cleanup() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
