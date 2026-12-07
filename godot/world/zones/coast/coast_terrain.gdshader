// 바닷가 땅. 들녘 땅 셰이더(world/terrain.gdshader)에서 눈과 바퀴 자국을 빼고 젖은 갯벌을 물때에 맞춰 셈함.
// 들녘은 물에서 위로 갈수록 마르지만, 바닷가는 방금 드러난 갯벌이 가장 젖고 물에서 멀어질수록 마름.
// 물높이(water_level, 미터)는 물때마다 장면에서 넣음. 잔잡음과 결 무늬 없음(그림 방향).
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
	// 젖은 갯벌: 물 가까이가 가장 어둡고 매끈하고, 물높이 위 wet_band 에서 마른 빛으로
	float above = wpos.y - water_level;
	float wet = 1.0 - smoothstep(0.03, wet_band, above);
	c = mix(c, c * wet_color * 1.5, wet * 0.85);
	float f = fade_on * smoothstep(fade_r0, fade_r1, length(wpos.xz));
	ALBEDO = c * (1.0 - f);
	EMISSION = fade_color * f;
	ROUGHNESS = mix(1.0, 0.6, wet);
}
