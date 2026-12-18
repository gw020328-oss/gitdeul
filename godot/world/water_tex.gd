class_name WaterTex
extends RefCounted
## 물결 무늬(노멀맵). 바깥 그림 파일 없이 고도의 잡음(FastNoiseLite)으로 이음매 없는 높이 그림을 만들고 노멀맵으로 바꿈.
## 물 셰이더 셋(world/water_common.gdshaderinc 의 wave_nm)이 씀. 만드는 데 2~4ms(엔진 안의 셈이라 GDScript 로 화소를 돌지 않음).
## 정적 변수에 붙들어 두면 끝날 때 남은 자원으로 걸리므로 두지 않고, 재질을 만들 때마다 새로 만듦(같은 씨라 늘 같은 그림).

const SIZE := 256


static func normal_map(bump := 7.2) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.036
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4
	n.fractal_lacunarity = 2.15
	n.fractal_gain = 0.5
	var img := n.get_seamless_image(SIZE, SIZE, false, false, 0.15, true)
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(bump)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
