class_name WorldTex
extends RefCounted
## 땅과 물건에 입히는 절차적 PBR 무늬(노멀맵, 잔결, 눈 결).
## 바깥 그림 파일 없이 FastNoiseLite 로 이음매 없는 밉맵 텍스처를 만듦(약 2~4ms).
## 정적 캐시를 두지 않아 종료 시 자원 누수(leaked)가 나지 않음. 같은 씨앗이라 늘 같은 그림이 나옴.

const GROUND_SIZE := 192
const DETAIL_SIZE := 128
const PROP_SIZE := 192


## 땅의 미세 굴곡 노멀맵(흙덩이, 잔모래, 눈 표면의 미세 요철)
static func ground_normal(bump := 5.5) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 41
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.055
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4
	n.fractal_lacunarity = 2.15
	n.fractal_gain = 0.52
	var img := n.get_seamless_image(GROUND_SIZE, GROUND_SIZE, false, false, 0.15, true)
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(bump)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## 땅의 잔결 묶음(RGBA8):
##   R: 고운 흙·자갈·짚 부스러기 결
##   G: 바람에 쓸린 눈결(능선형 사스트루기)
##   B: 고주파 서리·눈 결정 반짝임 바탕
##   A: 넓은 유기적 토양·습기 얼룩
static func ground_detail() -> ImageTexture:
	var n_r := FastNoiseLite.new()
	n_r.seed = 103
	n_r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_r.frequency = 0.09
	n_r.fractal_type = FastNoiseLite.FRACTAL_FBM
	n_r.fractal_octaves = 4
	n_r.fractal_gain = 0.55

	var n_g := FastNoiseLite.new()
	n_g.seed = 211
	n_g.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_g.frequency = 0.032
	n_g.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n_g.fractal_octaves = 3
	n_g.fractal_gain = 0.5

	var n_b := FastNoiseLite.new()
	n_b.seed = 307
	n_b.noise_type = FastNoiseLite.TYPE_CELLULAR
	n_b.frequency = 0.34
	n_b.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE

	var n_a := FastNoiseLite.new()
	n_a.seed = 409
	n_a.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_a.frequency = 0.022
	n_a.fractal_type = FastNoiseLite.FRACTAL_FBM
	n_a.fractal_octaves = 3

	var ir := n_r.get_seamless_image(DETAIL_SIZE, DETAIL_SIZE, false, false, 0.15, true)
	var ig := n_g.get_seamless_image(DETAIL_SIZE, DETAIL_SIZE, false, false, 0.15, true)
	var ib := n_b.get_seamless_image(DETAIL_SIZE, DETAIL_SIZE, false, false, 0.15, true)
	var ia := n_a.get_seamless_image(DETAIL_SIZE, DETAIL_SIZE, false, false, 0.15, true)

	var dr := ir.get_data()
	var dg := ig.get_data()
	var db := ib.get_data()
	var da := ia.get_data()
	var count := DETAIL_SIZE * DETAIL_SIZE
	var out := PackedByteArray()
	out.resize(count * 4)
	for i in count:
		var o := i * 4
		out[o] = dr[i]
		out[o + 1] = dg[i]
		out[o + 2] = db[i]
		out[o + 3] = da[i]
	var img := Image.create_from_data(DETAIL_SIZE, DETAIL_SIZE, false, Image.FORMAT_RGBA8, out)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## 위에서 본 마른 풀 깔개(RGBA8, 이음매 없음). 들녘 땅이 풀밭과 논에서 맨흙이 아니라 눕고 엉킨 겨울 풀로 읽히게 함(GD-0 위에서 본 땅).
##   R: 풀잎의 밝기(밑동 어둡고 끝 밝음, 틈은 어두움), G: 풀잎이 덮은 정도(틈 0), B: 풀잎마다의 빛깔 갈래(0 잿빛 묵은 풀, 1 금빛), A: 255
## 작은 풀잎 그림(방향 12 x 길이 2 x 밝기 3)을 먼저 그리고 blend_rect 로 2천여 번 찍어 만듦(고도 안에서 섞으니 빠름).
## 바이트는 정적 배열에 한 번만 둠(Object 가 아니라 끝날 때 새는 것으로 잡히지 않음). 같은 씨앗이라 늘 같은 그림
const STRAW_SIZE := 256
static var _straw_bytes := PackedByteArray()


static func straw() -> ImageTexture:
	if _straw_bytes.is_empty():
		_straw_bytes = _make_straw()
	var img := Image.create_from_data(STRAW_SIZE, STRAW_SIZE, false, Image.FORMAT_RGBA8, _straw_bytes)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _make_straw() -> PackedByteArray:
	const W := STRAW_SIZE
	const DIRS := 12
	var lens: Array[int] = [13, 24]
	# 밝기 갈래: [밑동, 끝, 빛깔 갈래]. 아래 겹(어둡고 잿빛)부터 위 겹(밝고 금빛)으로 찍음
	var tones: Array = [[0.30, 0.62, 0.25], [0.42, 0.82, 0.55], [0.55, 1.0, 0.85]]
	var sprites := {}
	for d in DIRS:
		for li in lens.size():
			for ti in tones.size():
				sprites[Vector3i(d, li, ti)] = _blade_sprite(TAU * d / DIRS, lens[li], tones[ti], d * 7 + li * 3 + ti)
	var img := Image.create(W, W, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.16, 0.0, 0.5, 1.0))
	var r := RandomNumberGenerator.new()
	r.seed = 9127
	var counts: Array[int] = [900, 900, 700]
	for ti in tones.size():
		for i in counts[ti]:
			var x := r.randf() * W
			var y := r.randf() * W
			# 풀잎이 눕는 쪽: 넓게 천천히 바뀌는 결 + 잎마다 흩어짐(엉킨 풀)
			var flow := sin(x * TAU / W + 1.3) * 1.6 + cos(y * TAU / W + 0.4) * 1.3 + sin((x + y) * TAU * 2.0 / W) * 0.5
			var ang := flow + r.randfn(0.0, 0.55)
			var d := posmod(roundi(ang / TAU * DIRS), DIRS)
			var li := 1 if r.randf() < 0.55 else 0
			var sp: Image = sprites[Vector3i(d, li, ti)]
			var sw := sp.get_width()
			var px := int(x) - sw / 2
			var py := int(y) - sw / 2
			var rect := Rect2i(0, 0, sw, sw)
			for ox in [0, -W, W]:
				for oy in [0, -W, W]:
					var qx: int = px + ox
					var qy: int = py + oy
					if qx + sw <= 0 or qy + sw <= 0 or qx >= W or qy >= W:
						continue
					img.blend_rect(sp, rect, Vector2i(qx, qy))
	return img.get_data()


## 풀잎 하나(바탕 투명). 밑동에서 끝으로 가늘어지고 조금 휨. 알파가 덮은 정도, R 이 밝기
static func _blade_sprite(ang: float, length: int, tone: Array, seed: int) -> Image:
	var sw := length + 6
	var data := PackedByteArray()
	data.resize(sw * sw * 4)
	data.fill(0)
	var dir := Vector2(cos(ang), sin(ang))
	var side := Vector2(-dir.y, dir.x)
	var bend := (float(seed % 5) - 2.0) * 0.6
	var base := Vector2(sw, sw) * 0.5 - dir * length * 0.5
	var steps := length * 2
	var b0: float = tone[0]
	var b1: float = tone[1]
	var hue: float = tone[2]
	for s in steps + 1:
		var t := float(s) / steps
		var p := base + dir * length * t + side * bend * t * t
		var half := 1.15 * (1.0 - 0.75 * t) + 0.35
		var lum := lerpf(b0, b1, pow(t, 0.8))
		var cx := int(floorf(p.x))
		var cy := int(floorf(p.y))
		for yy in range(cy - 1, cy + 3):
			for xx in range(cx - 1, cx + 3):
				if xx < 0 or yy < 0 or xx >= sw or yy >= sw:
					continue
				var dd := Vector2(xx + 0.5, yy + 0.5).distance_to(p)
				var a := clampf(half + 0.5 - dd, 0.0, 1.0)
				var o := (yy * sw + xx) * 4
				if a * 255.0 > data[o + 3]:
					data[o] = int(lum * 255.0)
					data[o + 1] = 255
					data[o + 2] = int(hue * 255.0)
					data[o + 3] = int(a * 255.0)
	return Image.create_from_data(sw, sw, false, Image.FORMAT_RGBA8, data)


## 물건(나무껍질, 판자, 짚, 돌)의 미세 표면 노멀맵
static func prop_normal(bump := 4.8) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 73
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.06
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4
	n.fractal_lacunarity = 2.1
	n.fractal_gain = 0.54
	var img := n.get_seamless_image(PROP_SIZE, PROP_SIZE, false, false, 0.15, true)
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(bump)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
