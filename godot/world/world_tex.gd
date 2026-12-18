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
