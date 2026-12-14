extends TestCase
## 냇가 칸의 장단점(칸마다_장단점_표 봄 냇가): 마을의 장점 둘, 깊은 물의 불청객 몫, 칸 설명


func test_냇가_칸의_장단점() -> bool:
	var c := Content.new()
	var st := Store.new(c, "user://test_tile_tradeoffs.json")
	var rl := Rules.new(c, st, FieldModel.shared())
	var z: Dictionary = c.zone("stream")
	# 마을 장점 하나: 피라미가 마을을 조금 좋아함(출처 있음)
	var lk: Array = c.sp.pirami.likes.filter(func(l): return l.tile == "village")
	eq(lk.size(), 1, "피라미가 마을을 좋아함")
	eq(lk[0].weight, "some", "크기는 조금")
	ok(str(lk[0].from).contains("만경강"), "출처가 있음")
	var n := {"riffle": 2, "village": 0, "bank": 30, "cells": 37}
	var m := n.duplicate()
	m.village = 3
	m.bank = 27
	ok(rl.score("pirami", m) > rl.score("pirami", n), "마을이 있으면 피라미 점수가 오름")
	# 마을 장점 둘: 낚시꾼은 마을이 있어야 옴(게임 규칙)
	eq(z.earn.guest.get("needs"), "village", "낚시꾼은 마을이 있어야 옴")
	# 깊은 물: 많으면 불청객이 조금 더 잘 옴. 크기는 꺼림의 조금(free 2, span 6, pen 0.5)
	eq(z.intruder.more.tile, "pool", "깊은 물이 불청객 몫")
	eq(Rules.over_part("some", 2), 0.0, "깊은 물 둘까지는 그대로")
	eq(Rules.over_part("some", 8), 0.5, "깊은 물 여덟이면 1.5배")
	ok(str(z.intruder.more.from).contains("2020"), "출처가 있음")
	# 칸 설명은 양쪽을 말함
	ok(str(z.tile.village.goodFor).contains("낚시꾼"), "마을 설명에 장점")
	ok(str(z.tile.riffle.goodFor).contains("깊은 물이 함께"), "여울 설명에 엇갈림")
	ok(str(z.tile.bankwood.goodFor).contains("벌이가 없다"), "물가 숲 설명에 단점")
	ok(str(z.tile.pool.goodFor).contains("배스"), "깊은 물 설명에 단점")
	return true
