class_name Text
extends RefCounted
## 글 도우미(웹 판 U.josa, U.joinNames).


## 받침에 따라 조사를 고름. josa("두루미", "이/가") -> "두루미가"
static func josa(word: String, pair: String) -> String:
	var ab := pair.split("/")
	var c := word.unicode_at(word.length() - 1) if word.length() > 0 else 0
	var has := false
	if c >= 0xAC00 and c <= 0xD7A3:
		var jong := (c - 0xAC00) % 28
		has = jong != 0
		if pair == "으로/로" and jong == 8:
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
