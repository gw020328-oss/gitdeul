// 바닷가 땅. 들녘 땅 셰이더(world/terrain.gdshader)에서 눈과 바퀴 자국을 빼고 젖은 갯벌을 물때에 맞춰 셈함.
// 들녘은 물에서 위로 갈수록 마르지만, 바닷가는 방금 드러난 갯벌이 가장 젖고 물에서 멀어질수록 마름.
// 물높이(water_level, 미터)는 물때마다 장면에서 넣음. 사진 같은 잔잡음 없음(그림 방향). 은은한 얼룩과 결, 갯벌의 물결 자국은 그래픽 올리기 8.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

uniform float water_level = -0.135;       // 미터. 물때가 바꿈
uniform float wet_band = 0.45;            // 미터. 물높이 위로 이만큼까지 젖음
uniform vec3 wet_color : source_color = vec3(0.46, 0.44, 0.46);
uniform vec3 warm_tint : source_color = vec3(1.0, 0.95, 0.86);
uniform vec3 cool_tint : source_color = vec3(0.94, 0.92, 0.99);
uniform float fade_on = 0.0;
uniform float fade_r0 = 11.7;
uniform float fade_r1 = 19.3;
uniform vec3 fade_color : source_color = vec3(0.95, 0.86, 0.76);

varying vec3 wpos;

#include "res://world/ground_detail.gdshaderinc"
#include "res://world/tend_land.gdshaderinc"

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = to_linear(COLOR.rgb);
	float big = vn(wpos.xz / 26.0) * 0.65 + vn(wpos.xz / 11.0 + 7.0) * 0.35;
	c *= mix(cool_tint, warm_tint, smoothstep(0.25, 0.75, big));
	c = ground_detail(c, wpos.xz);
	// 갯벌의 물결 자국: 물이 빠지며 남긴 잔물결 줄(0.5m 간격). 줄이 크게 굽이지고 군데군데 끊겨 무늬로 보이지 않게. 가까운 곳만
	float fw = length(fwidth(wpos.xz));
	float rk = grain * detail * (1.0 - smoothstep(0.05, 0.12, fw));
	if (rk > 0.001) {
		vec2 rp = wpos.xz + vec2(gd_noise(wpos.xz / 2.5), gd_noise(wpos.xz / 2.5 + 31.0)) * 1.6;
		float band = sin((rp.x * 0.9 + rp.y * 0.45) * 12.0);
		float crest = gd_noise(vec2(rp.x * 0.45 - rp.y * 0.9, rp.x * 0.9 + rp.y * 0.45) * 1.8);
		float patchy = smoothstep(0.4, 0.75, gd_noise(wpos.xz / 4.5 + 9.0)) * smoothstep(0.3, 0.6, crest);
		c *= 1.0 - smoothstep(0.4, 1.0, band) * 0.06 * patchy * rk;
	}
	// 젖은 갯벌: 물 가까이가 가장 어둡고 매끈하고, 물높이 위 wet_band 에서 마른 빛으로
	float above = wpos.y - water_level;
	float wet = 1.0 - smoothstep(0.03, wet_band, above + (gd_noise(wpos.xz * 0.9) - 0.5) * 0.12);
	c = mix(c, c * wet_color * 1.5, wet * 0.85);
	// 물가 바로 위는 물이 고여 더 짙음
	c *= 1.0 - (1.0 - smoothstep(0.0, 0.06, above)) * 0.15;
	// 가꾸는 화면: 구역의 테두리와 칸의 금, 구역 밖을 조금 가라앉힘(world/tend_land.gdshaderinc)
	c = tend_land(c, wpos.xz, 2.7);
	float f = fade_on * smoothstep(fade_r0, fade_r1, length(wpos.xz));
	float hz = tend_haze(wpos.xz);
	ALBEDO = c * (1.0 - f) * (1.0 - hz);
	EMISSION = (fade_color * f) * (1.0 - hz) + tl_haze_color * hz;
	ROUGHNESS = mix(1.0, 0.6, wet);
}
