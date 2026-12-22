class_name UiTutorialWords
extends RefCounted
## 첫 아침(튜토리얼)의 말과 기호의 짝을 한곳에 모은 표(GD-46). 말을 고치거나 기호 그림이 바뀌면 여기만 고침.
## 원칙(규원 12월 12일): 튜토리얼은 길고 자세해도 되고, 끝난 뒤의 화면에는 늘 떠 있는 글을 더하지 않음.
## 기호는 튜토리얼에서 한 번씩 화면에서 짚어 배움(GLYPHS). 다 배운 뒤에는 기호만 보고 놀 수 있게.
## 기호 이름은 ui/theme/icons 의 그림. "meter"는 올 가능성 막대, "stage1~3"은 들름, 머묾, 깃듦 표시(UiKit.Meter, UiKit.Stage)

## 장 다섯의 제목
const CHAPTERS := ["걷기와 둘러보기", "이웃 만나기", "가꾸기", "예보", "하루 마치기"]

## 안내의 말. [PC, 손가락(누른 곳으로 걷기), 막대로 걷기]. 비면 앞의 것을 씀. {이름}은 내용 자료에서 채움
const LINES := {
	"go_walk": ["M을 눌러 들녘으로 내려가요.", "왼쪽 위 '걷기'를 눌러 들녘으로 내려가요.", ""],
	"look": ["마우스로 들녘을 둘러보세요.", "화면을 끌어 들녘을 둘러보세요.", "오른쪽 반을 끌어 들녘을 둘러보세요."],
	"look_hint": ["화면을 한 번 누르면 둘러볼 수 있어요.", "한 손가락으로 끌면 둘러볼 수 있어요.", "화면 오른쪽을 한 손가락으로 끌면 둘러볼 수 있어요."],
	"walk": ["W A S D로 볏짚 놓인 논까지 걸어가요.", "볏짚 놓인 논을 눌러 걸어가요.", "왼쪽 막대로 볏짚 놓인 논까지 걸어가요."],
	"walk_hint": ["논은 {way}에 있어요. 땅 위 고리를 보고 W로 걸어요.", "논은 {way}에 있어요. 땅 위 고리 쪽을 눌러요.", "논은 {way}에 있어요. 왼쪽 반에 엄지를 대고 그쪽으로 밀어요."],
	"approach": ["{name} 무리예요. 자주 오는 '잦은 발길'이에요. 천천히 다가가요.", "", ""],
	"approach_hint": ["Shift 없이 {way}으로 천천히 걸어가요.", "두 번 누르지 말고 {way}으로 천천히 걸어가요.", "막대를 끝까지 밀지 말고 {way}으로 천천히 걸어가요."],
	"flew": ["놀라서 날았어요. 가만히 있으면 다시 내려앉아요.", "", ""],
	"watch": ["F로 쌍안경을 들고, {name_eul} 화면 가운데에 두고 바라보세요.", "'쌍안경'을 누르고, {name_eul} 화면 가운데에 두고 바라보세요.", ""],
	"watch_on": ["{name_eul} 화면 가운데에 두고 가만히 바라보세요.", "", ""],
	"watch_hint": ["멈춰서 3초쯤 가만히 바라보면 도감에 적혀요.", "", ""],
	"dex": ["도감에 '들름'이 적히고 돈이 늘었어요. B를 눌러 도감을 열어 봐요.", "도감에 '들름'이 적히고 돈이 늘었어요. 위의 책 그림을 눌러 봐요.", ""],
	"dex_hint": ["위 띠 오른쪽의 책 그림이 도감이에요.", "", ""],
	"go_tend": ["M을 눌러 땅을 가꾸러 가요.", "왼쪽 위 '가꾸기'를 눌러 땅을 가꾸러 가요.", ""],
	"paint": ["아래에서 칸을 골라 땅의 칸 둘을 바꿔요. ({n} / 2)", "", ""],
	"paint_hint": ["습지나 물을 골라 풀밭 칸을 눌러요. ({n} / 2)", "", ""],
	"straw": ["아래 '벌이'에서 볏짚을 팔면 돈이 늘어요. 먹이로 남겨도 돼요.", "아래 동전 그림 '벌이'에서 볏짚을 팔면 돈이 늘어요. 먹이로 남겨도 돼요.", ""],
	"ai_open": ["오른쪽 '예보'를 펼쳐요. 어떤 이웃이 올지 알려 줘요.", "오른쪽 '예보'를 눌러 열어요. 어떤 이웃이 올지 알려 줘요.", ""],
	"ai_pick": ["예보에서 {crane} 이름을 눌러 봐요.", "", ""],
	"ai_basis": ["{crane_un} '관찰 기록'과 '연구'로 내다봐요. '근거 보기'를 눌러요.", "", ""],
	"ai_read": ["예보는 사람들이 새를 본 기록에서 배웠어요. {crane_un} 연구에 나온 잠잘 물가도 봐요.", "", ""],
	"ai_hint": ["고른 이웃 아래 한 줄이 귀띔이에요. 무엇을 하면 좋을지 알려 줘요.", "", ""],
	"sleep": ["해가 져요. '잠자리에 들기'로 하루를 마쳐요.", "해가 져요. 위의 달 그림 '잠자리'로 하루를 마쳐요.", ""],
	"morning": ["둘째 아침이에요. 이웃이 편히 지내면 '들름'에서 '머묾', '깃듦'으로 바뀌어요.", "", ""],
}
## 손가락 여부가 아니라 화면 배치(폰, PC)로 고르는 줄(단추의 자리와 모양이 배치마다 다름)
const LAYOUT_LINES := ["straw", "ai_open", "sleep", "dex_hint"]
## 안내 줄 앞에 함께 보이는 기호(그 줄이 가리키는 단추의 그림)
const LINE_ICONS := {
	"go_walk": ["walk"], "go_tend": ["hex"], "dex": ["book"], "dex_hint": ["book"],
	"straw": ["coin"], "sleep": ["moon"], "morning": ["stage1", "stage2", "stage3"],
}

## 기호 배우기. 차례(step, 예보 장이면 fc)에 들면 그 기호가 화면에 보일 때 한 번 짚고 뜻을 알려 줌("다음"을 누르면 배운 것으로 저장).
## at: 짚을 곳(띠 이름/노드 이름/...). 띠는 top, tools, walkbar, ai(예보 판). 비면 화면에서 짚지 않고 안내 종이에 그림만.
## say, at 은 [PC, 손가락]. 하나면 둘 다. pc_only 는 손가락에는 짚을 곳이 없어 배우지 않는 기호(시험이 셈에서 뺌)
const GLYPHS := [
	{"key": "mode", "ch": 1, "step": 1, "show": ["walk", "hex"], "at": ["top/ModeButton"],
		"say": ["왼쪽 위 단추로 화면을 바꿔요. 신발 자국은 걷기, 육각형은 가꾸기예요."]},
	# 흔적 조사(1.1): 위 띠의 수첩을 짚고 돋보기와 조사함을 보임. 흔적은 날마다 있지 않아 첫 아침에 살피기를 시키지는 않음
	{"key": "survey", "ch": 2, "step": 4, "show": ["magnifier", "survey_box"], "at": ["survey/Notebook"],
		"say": ["흔적은 돋보기(G)로 살펴 수첩에 적고, 탐조대의 조사함에 내요.", "흔적은 돋보기를 눌러 살펴 수첩에 적고, 탐조대의 조사함에 내요."]},
	# 글 줄인 화면(GD-67)의 PC 글쇠 안내: 낱말 대신 기호. 손가락에는 글쇠 안내가 없어 짚을 곳이 없으므로 건너뜀. 쌍안경(F)을 배우기 바로 앞, 글쇠 안내를 짚는 차례
	{"key": "keys", "pc_only": true, "ch": 2, "step": 4, "show": ["walk", "eye", "hex"], "at": ["walkbar/Keys", "walkbar/NoKeysOnTouch"],
		"say": ["아래 키 옆 기호가 그 키로 하는 일이에요. 올려놓으면 이름이 나와요."]},
	{"key": "binoc", "ch": 2, "step": 4, "show": [], "at": ["walkbar/Keys", "walkbar/Binoc"],
		"say": ["쌍안경(F)으로 보면 멀리서도 바라볼 수 있어요. 가까이 가면 이웃이 놀라요.", "'쌍안경'으로 보면 멀리서도 바라볼 수 있어요. 가까이 가면 이웃이 놀라요."]},
	{"key": "tile_kind", "ch": 3, "step": 6, "fc": -1, "show": ["hex", "coin"], "at": ["tools/Chips"],
		"say": ["단추의 빛깔 육각형은 땅의 종류, 동전 앞 숫자는 한 칸 바꾸는 돈이에요."]},
	{"key": "tile_icons", "ch": 3, "step": 6, "fc": -1, "show": ["bird"], "at": ["tools/Icons"],
		"say": ["단추 아래 기호는 이 땅을 좋아하는(초록 세모) 이웃과 꺼리는(붉은 세모) 이웃이에요."]},
	{"key": "tile_more", "ch": 3, "step": 6, "fc": -1, "show": [], "at": ["tools/Chips"],
		"say": ["단추에 마우스를 올려놓으면 그 땅의 풀이가 나와요.", "단추를 길게 누르면 그 땅의 풀이가 나와요."]},
	{"key": "money", "ch": 3, "step": 6, "fc": -1, "after_paint": true, "show": ["coin"], "at": ["top/Money"],
		"say": ["위의 동전 숫자가 가진 돈이에요. 칸을 바꾸면 줄고, 볏짚을 팔면 늘어요."]},
	{"key": "here", "ch": 4, "step": 6, "fc": 0, "show": ["eye"], "at": ["ai/Here"],
		"say": ["예보 줄의 눈 기호는 들녘에 와 있는 이웃이에요."]},
	{"key": "hard", "ch": 4, "step": 6, "fc": 0, "show": ["peak"], "at": ["ai/Row_crane/Hard"],
		"say": ["산 기호는 '어려운 발길'이에요. 오기 어려운 이웃이에요."]},
	{"key": "meter", "ch": 4, "step": 6, "fc": 0, "show": ["meter"], "at": ["ai/Row_crane/Meter"],
		"say": ["줄 끝 막대 셋은 얼마나 잘 올지예요. 많이 찰수록 잘 와요."]},
	{"key": "stamp", "ch": 4, "step": 6, "fc": 1, "show": [], "at": ["ai/Stamp_model"],
		"say": ["예보 위의 '관찰 기록' 도장은 새를 본 기록으로 내다본다는 뜻이에요."]},
	{"key": "stage", "ch": 5, "step": 8, "show": ["stage1", "stage2", "stage3"], "at": [],
		"say": ["새 발자국은 들름, 둥지는 머묾, 깃털은 깃듦이에요. 도감과 예보에 이 표시가 붙어요."]},
	# 글 줄인 화면(GD-67)의 위 띠: 때 이름(새벽, 낮...)을 빼고 해/달과 시계 막대만
	{"key": "time", "ch": 5, "step": 8, "show": ["sun", "moon"], "at": ["top/Clock"],
		"say": ["위의 해와 막대는 하루의 때예요. 해가 달로 바뀌면 저녁이에요."]},
]

## 할 일 단추와 건너뛰기의 말
const BTN_KEEP := "남겨 둘게요"
const BTN_NEXT := "다음"
const BTN_GOT := "알겠어요"
const SKIP := "건너뛰기"
const SKIP_AGAIN := "한 번 더 눌러요"
const SKIP_TOAST := ["안내를 건너뛰었어요", "설정에서 첫 아침을 다시 볼 수 있어요."]

## 끝의 정리 한 장(recap.gd). [기호, 말]
const RECAP_TITLE := "첫 아침을 마쳤어요"
const RECAP_LEARNED := [
	["eye", "걸으며 둘러보고, 쌍안경으로 가만히 바라보면 도감에 적혀요."],
	["hex", "땅의 칸을 바꾸면 찾아오는 이웃이 달라져요."],
	["meter", "예보의 막대와 귀띔을 보면 누가 올지, 무엇을 하면 좋을지 알 수 있어요."],
]
const RECAP_NEXT := ["sprout", "귀띔대로 칸을 바꾸고, 다음 아침에 누가 왔는지 봐요."]
const RECAP_DONE := "마음껏 가꿀게요"


## 기호 하나(그림 이름이나 meter, stage1~3)를 화면 조각으로
static func glyph(name: String, m: Dictionary, color: Color = NotebookTheme.C.accent) -> Control:
	var c: Control
	if name == "meter":
		c = UiKit.Meter.new(2, false, float(m.meter))
	elif name.begins_with("stage"):
		c = UiKit.Stage.new(int(name.substr(5)), "done", float(m.stg))
	else:
		c = UiKit.icon(name, float(m.icon) * 0.8, color)
	c.name = "G_" + name
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
