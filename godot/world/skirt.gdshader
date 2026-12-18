// 흙 단면(가꾸는 화면의 두툼한 육각 대지 절단면).
// 지층 띠, 잔돌·뿌리 미세 노멀, 윗면의 습한 표토 띠, 수직 차폐(AO)로 실제 깎아낸 대지 단면 같은 질감을 냄
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform sampler2D ground_nm : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 wn_v;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn_v = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// 수평 지층 물결: 흙층마다 약간 다른 명도와 질감
	float along = wpos.x * 0.7 + wpos.z * 0.7;
	float strata_y = wpos.y * 2.8 + vn(vec2(along * 0.35, 1.3)) * 0.55;
	float strata = sin(strata_y * 4.5) * 0.5 + 0.5;
	float grit = vn(vec2(along * 1.6, wpos.y * 2.4));
	// 윗가장자리 표토의 짙은 습기 띠 + 바닥 쪽 접촉 음영
	float top_dark = smoothstep(-0.35, 0.05, wpos.y);
	float bot_ao = smoothstep(-2.35, -1.65, wpos.y);
	vec3 c = COLOR.rgb * mix(0.88, 1.08, strata * 0.6 + grit * 0.4);
	c *= mix(1.0, 0.80, top_dark * 0.65);

	// 흙벽 요철 노멀(표면 접선 방향으로 살짝 흔듦)
	vec2 nm = texture(ground_nm, vec2(along * 0.25, wpos.y * 0.38)).xy * 2.0 - 1.0;
	vec3 n = normalize(wn_v);
	vec3 tang = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 wnorm = normalize(n + tang * nm.x * 0.28 + vec3(0.0, 1.0, 0.0) * nm.y * 0.28);
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);

	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.76, grit);
	SPECULAR = 0.25;
	AO = mix(0.55, 1.0, bot_ao) * mix(0.86, 1.0, grit);
}
