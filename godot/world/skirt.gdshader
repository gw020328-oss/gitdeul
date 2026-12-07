// 흙 단면(그래픽 올리기 7, 웹 판 buildSkirt). 가꾸는 화면에서 판을 두툼한 육각 덩어리로 보이게 함
// 정점 빛깔(sRGB)이 흙의 줄. 위는 짙은 겉흙, 아래로 갈수록 밝아져 바탕빛에 녹음. 그물은 world/terrain.gd 의 _build_skirt
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_back;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
