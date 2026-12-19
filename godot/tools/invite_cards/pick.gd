extends SceneTree
## 도감 카드 자료(data/invite_cards.json)를 뽑는 스크립트(GD-46). 주인은 나영. 화면 없이 돎:
##   godot --headless --path godot --script res://tools/invite_cards/pick.gd
## 지금 하는 일: SPECIES 의 종마다 content/species.json 의 likes 와 dislikes 를 읽어 칸 id 만 센 것(strong)부터 줄 세우고,
## 예보의 출처(model 또는 rule)를 정해 invite_cards.json 을 다시 씀. 꼴은 data/README.md 의 invite_cards.json 표.
## 같은 자료로 다시 돌리면 파일이 한 글자도 바뀌지 않음(git diff 가 비면 됨).

const SPECIES := ["wfgoose", "swan", "eoreumchi"]   # 나영: 뽑을 종. 늘리거나 species.json 의 모든 종으로
const SRC := "res://data/content/species.json"
const OUT := "res://data/invite_cards.json"
## 파일 머리의 풀이(_안내). 이 스크립트가 늘 이것으로 씀
const NOTE := "도감의 '이렇게 하면 찾아와요' 카드 자료(GD-46). 꼴은 godot/data/README.md의 표. likes와 dislikes는 content/species.json의 같은 종의 likes, dislikes에서 칸 id만 센 것(strong)부터 옮김. source는 그 종의 예보를 무엇이 내는가(model 또는 rule). tools/invite_cards/pick.gd 가 다시 씀. 지금은 세 종만 있고 나머지는 나영이 채움"


func _initialize() -> void:
	await process_frame                           # Game(자동으로 붙는 노드)이 자료와 규칙을 다 읽을 때까지
	var game := root.get_node("Game")
	var all: Dictionary = {}                      # 종 id 마다 species.json 의 한 줄
	for sp in Num.parse_json(FileAccess.get_file_as_string(SRC)).species:
		all[str(sp.id)] = sp
	var cards: Array = []                         # [종 id, 카드 한 줄] 의 목록(적는 차례 그대로)
	for id in SPECIES:
		if not all.has(id):
			printerr("species.json 에 없는 종: ", id)
			continue
		var sp: Dictionary = all[id]
		var card := {
			"likes": _tiles(sp.get("likes", [])),
			"dislikes": _tiles(sp.get("dislikes", [])),
			"source": "model" if game.rules.basis_kind(id) == "model" else "rule",
		}
		# 나영: 학생 모델에서 뽑는 곳. 지금은 species.json 의 문헌 자료만 씀.
		# 모델이 맡는 종(source 가 model)은 그 구역 모델(game.rules.model(구역 id), 자료는 data/student_field.json 등)이
		# 어느 칸을 세게 보는지로 likes 와 dislikes 의 차례를 다시 정할 수 있음
		cards.append([id, card])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(_write(NOTE, cards))
	f.close()
	print("씀: %s (%d종)" % [OUT, cards.size()])
	quit(0)


## likes 나 dislikes 에서 칸 id 만, 센 것(strong)부터. 같은 세기는 적힌 차례
func _tiles(list: Array) -> Array:
	var strong: Array = []
	var rest: Array = []
	for l in list:
		if not (l is Dictionary):
			continue
		(strong if str(l.get("weight", "")) == "strong" else rest).append(str(l.tile))
	return strong + rest


## 사람이 읽기 좋은 꼴로 씀(목록은 한 줄에)
func _write(note: String, cards: Array) -> String:
	var t := "{\n  \"_안내\": %s,\n  \"species\": {\n" % JSON.stringify(note)
	for i in cards.size():
		var c: Dictionary = cards[i][1]
		t += "    %s: {\n" % JSON.stringify(cards[i][0])
		t += "      \"likes\": %s,\n" % _list(c.likes)
		t += "      \"dislikes\": %s,\n" % _list(c.dislikes)
		t += "      \"source\": %s\n" % JSON.stringify(c.source)
		t += "    }" + ("," if i < cards.size() - 1 else "") + "\n"
	return t + "  }\n}\n"


func _list(a: Array) -> String:
	return "[" + ", ".join(a.map(func(x): return JSON.stringify(x))) + "]"
