// 빽빽한 겨울 들풀·억새·논 그루터기 전용 양면 PBR 셰이더(벨워터 스타일의 부드러운 풀밭 카펫).
// 뿌리가 검게 꺾이지 않고 흙빛과 자연스럽게 이어지며, 위쪽으로 부드럽게 밝아지고 낮은 겨울 햇빛에 황금빛 역광(BACKLIGHT)이 감돔.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float sway = 0.065;
uniform float sway_speed = 1.05;
uniform float rough_val = 0.68;
uniform float spec_val = 0.28;
uniform float backlight_amt = 0.62;
uniform float frost_tip = 0.10;
// 멀어지면 풀을 땅으로 눌러 사라지게 함(걷는 화면만, scatter.gd 가 넣음). 조각이 꺼지기 전에 다 사라져 갑자기 꺼지는 것이 안 보임
uniform float fade_on = 0.0;
uniform float fade_near = 20.0;
uniform float fade_far = 36.0;

varying float hn;
varying float inst_var;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
	hn = clamp(UV.y, 0.0, 1.0);
	vec3 o = MODEL_MATRIX[3].xyz;
	inst_var = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	if (fade_on > 0.5) {
		float fk = 1.0 - smoothstep(fade_near, fade_far, length(o - CAMERA_POSITION_WORLD));
		VERTEX *= vec3(mix(0.5, 1.0, fk), fk, mix(0.5, 1.0, fk));
	}

	// 들판을 훑고 지나가는 부드러운 겨울 바람 물결
	float wave = o.x * 0.38 + o.z * 0.26;
	float loc = o.x * 2.1 + o.z * 1.7;
	float t = TIME * sway_speed;
	float gust = 0.62 + 0.38 * sin(t * 0.7 - wave);
	float bend = hn * hn * sway * sc.y * gust;
	vec3 w = vec3(
		(sin(t * 1.3 + loc) + 0.35 * sin(t * 2.6 + loc * 1.5) + 0.38) * bend,
		-bend * 0.16,
		cos(t * 1.05 + loc) * 0.45 * bend
	);
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += vec3(dot(m[0], w) / (sc.x * sc.x), dot(m[1], w) / (sc.y * sc.y), dot(m[2], w) / (sc.z * sc.z));
	// 풀잎 법선을 위쪽으로 크게 눕혀 뒷면이 까맣게 죽지 않고 부드러운 풀밭 카펫처럼 햇빛을 받음
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.78));
}

void fragment() {
	// 뿌리는 흙과 자연스럽게 이어지는 차분한 황토빛, 끝으로 갈수록 햇빛 머금은 마른 밀짚·억새빛
	vec3 c = COLOR.rgb * mix(0.90, 1.12, inst_var);
	float root_ao = mix(0.64, 1.0, smoothstep(0.0, 0.42, hn));
	c *= mix(0.84, 1.14, hn);
	// 잎 끝에 살짝 서린 겨울 서리빛
	c = mix(c, vec3(0.90, 0.90, 0.89), smoothstep(0.76, 1.0, hn) * frost_tip);
	ALBEDO = c;
	ROUGHNESS = mix(rough_val + 0.10, rough_val - 0.06, hn);
	SPECULAR = spec_val;
	AO = root_ao;
	// 낮은 겨울 햇빛이 마른 억새·들풀을 통과할 때 나는 따스한 금빛 투과
	BACKLIGHT = c * backlight_amt * (0.55 + 0.75 * hn);
}
