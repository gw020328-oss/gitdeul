class_name UiPaper
extends RefCounted
## 수첩 종이 한 장의 결(GD-46, 화면에서 AI 티 걷기). 코드로 작은 그림 한 장을 한 번 만들어 9칸으로 늘려 씀.
## 결: 옅은 섬유 얼룩, 살짝 고르지 않은 가장자리, 오른쪽 아래로 붙은 얇은 그림자(종이가 장면 위에 놓인 느낌).
## 빛깔은 그림이 아니라 modulate_color(테마의 C)로 입힘. 그림은 배율(PC 1, 폰 2)마다 하나(paper_1.png, paper_2.png).
## 그림은 아래 make()가 그린 것을 구워 둔 것(내려받은 것이 아님). 결을 바꾸면 다시 구움:
##   godot --headless --path godot --script res://ui/theme/paper_make.gd
## 셰이더나 큰 그림을 쓰지 않음(폰에서 가볍게). 정적 캐시를 두면 끝날 때 남은 자원 오류가 나서 파일로 둠.

## 그림 한 변(화소). 가운데는 되풀이(TILE)라 결의 크기가 창 크기와 상관없이 같음
const SIZE := 64
## 9칸의 가장자리 폭(화소)
const MARGIN := 10

const DIR := "res://ui/theme/"


## 구워 둔 결 그림. k 는 배율(1 PC, 2 폰)
static func texture(k: int) -> Texture2D:
	return load(DIR + "paper_%d.png" % clampi(k, 1, 2))


## 결 그림을 새로 그림(paper_make.gd 가 구울 때만 씀)
static func make(k: int) -> Image:
	var n := SIZE * k
	var sh := 2 * k                 # 그림자 어긋남
	var edge := n - 1 - sh          # 종이의 끝 화소
	var rng := RandomNumberGenerator.new()
	rng.seed = 4602 + k
	# 가장자리의 고르지 않음: 네 변마다 부드럽게 오르내리는 0~1.2 화소
	var rough := []
	for side in 4:
		var raw := PackedFloat32Array()
		raw.resize(n)
		for i in n:
			raw[i] = rng.randf()
		var sm := PackedFloat32Array()
		sm.resize(n)
		for i in n:
			var s := 0.0
			for d in range(-3, 4):
				s += raw[(i + d + n) % n]
			sm[i] = s / 7.0 * 1.2 * float(k)
		rough.append(sm)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var cr := 1.5 * float(k)        # 모서리의 아주 작은 둥긂
	for y in n:
		for x in n:
			var a := _cover(x, y, edge, cr, rough)
			if a > 0.0:
				# 섬유 얼룩: 대부분 흰빛, 드문드문 아주 옅게 어두움. 가로로 조금 길게
				var g := 1.0 - rng.randf() * 0.035
				if rng.randf() < 0.05:
					g -= 0.03
				var col := Color(g, g, g * 0.995, a)
				# 가장자리 바로 안쪽은 아주 조금 어둡게(종이의 두께)
				var d := mini(mini(x, y), mini(edge - x, edge - y))
				if d < k:
					col = Color(col.r * 0.93, col.g * 0.92, col.b * 0.9, a)
				img.set_pixel(x, y, col)
			else:
				var s := _cover(x - sh, y - sh, edge, cr, rough)
				if s > 0.0:
					img.set_pixel(x, y, Color(0.32, 0.26, 0.18, 0.28 * s))
	return img


## (x, y) 가 종이에 덮이는 정도 0~1(가장자리는 고르지 않고 부드러움)
static func _cover(x: int, y: int, edge: int, cr: float, rough: Array) -> float:
	if x < 0 or y < 0 or x > edge or y > edge:
		return 0.0
	var dl: float = float(x) - float(rough[0][y]) * 0.5
	var dr: float = float(edge - x) - float(rough[1][y]) * 0.5
	var dt: float = float(y) - float(rough[2][x]) * 0.5
	var db: float = float(edge - y) - float(rough[3][x]) * 0.5
	var d := minf(minf(dl, dr), minf(dt, db))
	# 모서리
	var cx := minf(float(x), float(edge - x))
	var cy := minf(float(y), float(edge - y))
	if cx < cr and cy < cr:
		var v := Vector2(cr - cx, cr - cy).length()
		d = minf(d, cr - v)
	return clampf(d + 0.6, 0.0, 1.0)


## 종이 판(테마의 Card, Sheet, 띠). bg 빛깔을 입힘. 안쪽 여백은 NotebookTheme.card 와 같음
static func box(m: Dictionary, bg: Color, alpha: float = 0.94) -> StyleBoxTexture:
	var k := 2 if m.get("kind") == UiLayout.PHONE else 1
	var sb := StyleBoxTexture.new()
	sb.texture = texture(k)
	var mg := float(MARGIN * k)
	sb.texture_margin_left = mg
	sb.texture_margin_top = mg
	sb.texture_margin_right = mg
	sb.texture_margin_bottom = mg
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	# 그림자는 판의 바깥으로(안의 글 자리는 그대로)
	sb.expand_margin_right = 2.0 * k
	sb.expand_margin_bottom = 2.0 * k
	sb.modulate_color = Color(bg, bg.a * alpha)
	var p := float(m.gap)
	sb.content_margin_left = p * 1.4
	sb.content_margin_right = p * 1.4
	sb.content_margin_top = p
	sb.content_margin_bottom = p
	return sb
