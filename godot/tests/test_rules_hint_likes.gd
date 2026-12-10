extends TestCase
## AI 판단 창의 귀띔은 좋아하는 땅부터 말함(3차 회의, 준형 8번).
## 칠게는 펄(강하게)과 섞인 바닥(강하게)을 좋아하고 모래는 조금(22%)만 좋아함. 펄과 섞인 바닥이 넉넉한데 "모래가 없어요"라고 하면
## 모래가 꼭 있어야 하는 것처럼 들림. 점수와 규칙은 그대로이고 글과 고르는 차례만 봄.


func test_칠게_좋아하는_땅이_넉넉하면_모래는_덤으로_말함() -> bool:
	Game.new_game("", "")
	var R := Game.rules
	var n := {"mud": 10, "mixed": 6, "sand": 0, "cells": 16}
	var s := R.why("mudcrab", n)
	ok(not s.begins_with("모래가 없어요") and not s.begins_with("모래가 모자라요"), "모래가 꼭 있어야 하는 말이 아님 (%s)" % s)
	ok(s.begins_with("모래도 있으면 조금 더 좋아해요."), "모래는 있으면 조금 더 좋다고 말함 (%s)" % s)
	return true


func test_칠게_펄이_모자라면_펄부터_말함() -> bool:
	Game.new_game("", "")
	var R := Game.rules
	var n := {"mud": 3, "mixed": 6, "sand": 0, "cells": 16}
	var s := R.why("mudcrab", n)
	ok(s.begins_with("펄이 모자라요."), "강하게 좋아하는 펄이 먼저 (%s)" % s)
	return true


func test_조금만_좋아하는_땅뿐인_이웃은_그대로() -> bool:
	Game.new_game("", "")
	var R := Game.rules
	var s := R.why("spoonbill", {"mud": 0, "channel": 0, "cells": 16})
	ok(s.begins_with("펄이 없어요.") or s.begins_with("물길이 없어요."), "저어새는 바라는 땅이 없다고 말함 (%s)" % s)
	return true


func test_점수는_그대로() -> bool:
	Game.new_game("", "")
	var R := Game.rules
	near(R.score("mudcrab", {"mud": 10, "mixed": 6, "sand": 0, "cells": 16}), (2.0 + 2.0 + 0.0) / 5.0, 1e-9, "칠게 점수(펄 1, 섞임 1, 모래 0의 가중 평균)")
	return true
