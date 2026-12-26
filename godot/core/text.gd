class_name Text
extends RefCounted
## 글 도우미(웹 판 U.josa, U.joinNames).

## 읽으면 받침으로 끝나는 끝자리 숫자(영 일 삼 육 칠 팔), 그 가운데 ㄹ 받침(일 칠 팔: "1로", "7로")
const DIGIT_JONG := [0, 1, 3, 6, 7, 8]
const DIGIT_RIEUL := [1, 7, 8]


## 받침에 따라 조사를 고름. josa("두루미", "이/가") -> "두루미가"
## 숫자로 끝나는 말은 끝자리를 읽는 소리로 가름: josa("9", "이에요/예요") -> "9예요"(구), josa("40", "이에요/예요") -> "40이에요"(십)
static func josa(word: String, pair: String) -> String:
	var ab := pair.split("/")
	var c := word.unicode_at(word.length() - 1) if word.length() > 0 else 0
	var has := false
	if c >= 0xAC00 and c <= 0xD7A3:
		var jong := (c - 0xAC00) % 28
		has = jong != 0
		if pair == "으로/로" and jong == 8:
			has = false
	elif c >= 0x30 and c <= 0x39:
		# 영 일 삼 육 칠 팔은 받침이 있고 이 사 오 구는 없음. 0으로 끝나는 수(십, 백, 천, 만)도 받침이 있음
		has = (c - 0x30) in DIGIT_JONG
		if pair == "으로/로" and (c - 0x30) in DIGIT_RIEUL:
			has = false
	return word + (ab[0] if has else ab[1])


## ["두루미", "쇠기러기"] -> "두루미와 쇠기러기"
static func join_names(names: Array) -> String:
	if names.is_empty():
		return ""
	var s: String = names[0]
	for i in range(1, names.size()):
		s = (josa(s, "과/와") + " " if i == names.size() - 1 else s + ", ") + names[i]
	return s
