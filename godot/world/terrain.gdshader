// 땅 (판과 둘레의 들). 꼭짓점 빛깔(sRGB)이 바탕이고, 여기서는 넓고 느린 빛깔 변화, 물가의 젖은 흙, 둑길의 바퀴 자국만 더함.
// 사진 같은 잔잡음과 결 무늬(법선 그림)는 쓰지 않음(그림 방향). 은은한 얼룩과 결은 ground_detail.gdshaderinc(그래픽 올리기 8).
// UV.x 는 길의 세기(0~1), UV.y 는 칸의 눈 치우침(-9 이면 눈이 없는 곳). 눈 잡음(웹 판 fbm, terrain.gd 와 같은 셈)과 경계는 여기서 화소마다 그음. 땅 단위(2.7m) 셈은 terrain.gd 와 같음.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform float unit = 2.7;
uniform float water_level = -0.135;      // 미터 (땅 단위 -0.05)
uniform float ruts = 1.0;                 // 둑길의 바퀴 자국을 그리나(들녘 1). 구역의 terrain_params 가 정함
uniform float road_u = 6.26;              // 둘째 둑길의 자리(땅 단위)
uniform float view_ca = 0.825;
uniform float view_sa = -0.565;
uniform vec3 wet_color : source_color = vec3(0.42, 0.38, 0.34);
uniform vec3 rut_color : source_color = vec3(0.52, 0.45, 0.36);
uniform vec3 warm_tint : source_color = vec3(1.0, 0.94, 0.84);
uniform vec3 cool_tint : source_color = vec3(0.93, 0.92, 0.98);
uniform vec3 snow_color : source_color = vec3(0.941, 0.922, 0.89);
// source_color 가 붙은 값은 고도가 선형으로 바꿔 넣어 줌. 꼭짓점 빛깔(COLOR)만 여기서 바꿈
// 가꾸는 화면: 판에서 멀어질수록 바탕빛(하늘 아래쪽 빛)으로 사라짐
uniform float fade_on = 0.0;
uniform float fade_r0 = 11.7;             // 미터
uniform float fade_r1 = 19.3;
uniform vec3 fade_color : source_color = vec3(0.95, 0.86, 0.76);

varying vec3 wpos;

#include "res://world/ground_detail.gdshaderinc"

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

// 눈 잡음: WorldNoise 의 해시를 정수 자리마다 셈한 표(WorldNoise.hash_lut)를 읽어 CPU 와 같은 값을 냄. sin 을 GPU 에서 셈하면 값이 어긋남
uniform sampler2D hash_lut : filter_nearest, repeat_disable;
float lut_h(vec2 i) {
	ivec2 q = clamp(ivec2(i) + ivec2(256), ivec2(0), ivec2(511));
	return texelFetch(hash_lut, q, 0).r;
}
float vn_lut(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(lut_h(i), lut_h(i + vec2(1, 0)), f.x), mix(lut_h(i + vec2(0, 1)), lut_h(i + vec2(1, 1)), f.x), f.y);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = to_linear(COLOR.rgb);
	// 눈: 웹 판의 sstep(0.5, 0.6) 을 조금 좁혀 가장자리가 또렷하되 부드럽게. 가장자리에 아주 옅은 녹은 띠
	// 눈 가장자리는 꼭짓점 사이를 곧게 잇는 값이라 각지기 쉬워, 여러 크기의 잡음으로 굽이지게 흔들고 가장자리를 조금 넓게 녹임(그래픽 올리기 8)
	// 잡음의 합은 0~1(+-0.023)이라 치우침이 -0.6 아래면 눈도 녹은 띠도 생길 수 없음. 그런 곳(눈 없는 구역 전체)은 잡음 셈을 건너뜀
	float sn = 0.0;
	float melt = 0.0;
	if (UV.y > -0.6) {
		vec2 su = wpos.xz / unit * 0.9 + vec2(3.0, 7.0);
		float fbm = vn_lut(su) * 0.5 + vn_lut(su * 2.1 + vec2(7.0, 3.0)) * 0.3 + vn_lut(su * 4.3 + vec2(1.0, 5.0)) * 0.2;
		float sv = UV.y + fbm + (vn(wpos.xz * 1.3) - 0.5) * 0.03 + (gd_noise(wpos.xz * 4.1) - 0.5) * 0.015;
		sn = smoothstep(0.515, 0.585, sv);
		melt = smoothstep(0.45, 0.52, sv) * (1.0 - sn);
	}
	// 넓고 느린 빛깔 변화: 20~40m 크기의 따뜻한 곳과 서늘한 곳. 땅이 한 빛깔로 보이지 않게
	float big = vn(wpos.xz / 26.0) * 0.65 + vn(wpos.xz / 11.0 + 7.0) * 0.35;
	c *= mix(cool_tint, warm_tint, smoothstep(0.25, 0.75, big));
	c = ground_detail(c, wpos.xz);
	// 둑길의 바퀴 자국: 꼭짓점보다 가늘어서 여기서 그림 (웹 판 fieldAt 의 rut 셈)
	float path = UV.x;
	if (ruts > 0.5 && path > 0.01) {
		vec2 p = wpos.xz / unit;
		float u = p.x * view_ca + p.y * view_sa;
		float v = -p.x * view_sa + p.y * view_ca;
		float rv = 0.55 * sin(u * 0.16 + 0.7) + 0.25 * sin(u * 0.37 + 2.0) - 0.55 * sin(0.7) - 0.25 * sin(2.0);
		float ru = road_u + 0.4 * sin(v * 0.21 + 1.0);
		float da = abs(v - rv), db = abs(u - ru);
		float rut = da < 0.45 ? 1.0 - smoothstep(0.025, 0.07, abs(da - 0.12)) : 1.0 - smoothstep(0.025, 0.07, abs(db - 0.11));
		rut *= smoothstep(0.4, 0.9, path);
		c = mix(c, rut_color, rut * 0.55);
	}
	// 물가의 젖은 흙: 물 높이 바로 위가 어둡고(물이 스민 띠), 위로 갈수록 마름. 띠의 끝은 굽이짐
	float wv = wpos.y - water_level + (gd_noise(wpos.xz * 1.7) - 0.5) * 0.05;
	float wet = 1.0 - smoothstep(-0.01, 0.2, wv);
	float soak = 1.0 - smoothstep(0.0, 0.05, wv);
	c = mix(c, c * wet_color * 1.6, wet * 0.7);
	c *= 1.0 - soak * 0.18;
	c *= 1.0 - melt * 0.1;
	// 눈: 판판한 흰 면이 아니게, 바람에 쓸린 듯 아주 옅은 굴곡(밝고 푸르스름한 곳). 얇은 가장자리는 조금 푸르고 비침
	float drift = gd_noise(vec2(wpos.x * 0.6 + wpos.z * 0.9, wpos.z * 0.35 - wpos.x * 0.2) * 1.4);
	vec3 snow = snow_color * mix(vec3(0.93, 0.95, 1.0), vec3(1.02, 1.01, 1.0), drift);
	snow = mix(snow * vec3(0.9, 0.93, 0.99), snow, smoothstep(0.0, 0.6, sn));
	c = mix(c, snow, sn);
	float f = fade_on * smoothstep(fade_r0, fade_r1, length(wpos.xz));
	ALBEDO = c * (1.0 - f);
	EMISSION = fade_color * f;
	ROUGHNESS = 1.0;
}
