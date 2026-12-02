// 물과 얼음. 무광에 가까움. 거울 반사는 하지 않고, 비스듬히 볼수록 하늘빛을 섞음(설계 7장).
// ice 가 1 이면 들녘의 얼어붙은 무논과 물길: 옅고 따뜻한 회청빛, 가장자리에 눈.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform float ice = 0.0;
uniform vec3 deep_color : source_color = vec3(0.36, 0.50, 0.53);
uniform vec3 ice_color : source_color = vec3(0.78, 0.80, 0.84);
uniform vec3 sky_color : source_color = vec3(0.80, 0.84, 0.90);
uniform float sky_mix = 0.55;

varying vec3 wpos;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 base = mix(deep_color, ice_color, ice);
	// 얼음은 넓은 얼룩만 (금 간 무늬 없이)
	base *= 0.94 + 0.12 * vn(wpos.xz / 3.0) * ice;
	vec3 c = mix(base, sky_color, clamp(fres * sky_mix + 0.12, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = mix(0.32, 0.55, ice);
	SPECULAR = 0.35;
}
