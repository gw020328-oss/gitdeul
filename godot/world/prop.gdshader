// 흩뿌린 물건(glb)의 재질. 12월 7일 그래픽 올리기(GD-46)로 StandardMaterial3D 를 바꿈. 빛을 받는 방식은 예전과 같음(무광, 빛을 부드럽게 감쌈, 반짝임 없음)
// - 정점 빛깔 x 물건마다의 빛깔(MultiMesh)이 바탕빛. 예전 재질과 같음
// - 바람(sway): 풀, 갈대, 덤불, 나무의 위쪽이 바람에 흔들림. 높을수록 많이(bend_pow). 자리마다 박자가 달라 한꺼번에 움직이지 않음(웹 판 world3d.js 의 sway)
// - 밑동 그늘(ao): 땅에 닿은 곳이 어두움. Mobile 은 SSAO 가 없어 물건이 떠 보이는 것을 막음. 풀은 밑동 어둡고 끝 밝게(tip, 웹 판과 같음)
// 값은 world/prop_look.gd 가 물건마다 넣음.
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_back;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float vc_srgb = 1.0;      // 정점 빛깔이 sRGB 인가(glb 의 재질 그대로)
uniform float sway = 0.0;         // 꼭대기가 움직이는 폭(m, 크기 1 일 때)
uniform float bend_pow = 2.0;     // 높이에 따른 휨(클수록 꼭대기만)
uniform float sway_speed = 1.0;
uniform float h0 = 0.0;           // 그물의 바닥 높이(로컬)
uniform float h1 = 1.0;           // 그물의 높이(로컬)
uniform float ao = 0.0;           // 밑동 그늘의 세기(0~1)
uniform float ao_len = 0.3;       // 밑동 그늘이 닿는 높이(m)
uniform float tip = 0.0;          // 끝을 밝게(풀)

varying float hn;
varying float dy;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	// StandardMaterial3D 의 vertex_color_is_srgb 와 같은 셈(물건마다의 빛깔을 곱한 뒤, 같은 자리에서)
	if (vc_srgb > 0.5 && !OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
	float y = VERTEX.y - h0;
	hn = clamp(y / max(h1, 0.001), 0.0, 1.0);
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	dy = y * sc.y;
	if (sway > 0.0) {
		vec3 o = MODEL_MATRIX[3].xyz;
		float ph = o.x * 2.6 + o.z * 1.9;
		float t = TIME * sway_speed;
		float k = pow(hn, bend_pow) * sway * sc.y;
		// 바람은 한쪽(+x)으로 조금 기울어 있고 그 둘레로 흔들림. 큰 흔들림과 잔 떨림 둘
		vec3 w = vec3((sin(t * 1.1 + ph) + 0.3 * sin(t * 2.3 + ph * 1.7) + 0.5) * k, 0.0, cos(t * 0.9 + ph) * 0.5 * k);
		// 땅(세계) 쪽의 밀림을 그물 쪽으로: 돌림의 거꾸로(전치)를 크기로 나눔
		mat3 m = mat3(MODEL_MATRIX);
		VERTEX += vec3(dot(m[0], w) / (sc.x * sc.x), dot(m[1], w) / (sc.y * sc.y), dot(m[2], w) / (sc.z * sc.z));
	}
}

void fragment() {
	vec3 c = COLOR.rgb * albedo.rgb;
	float a = mix(1.0 - ao, 1.0, smoothstep(0.0, ao_len, dy));
	ALBEDO = c * a * (1.0 + tip * hn);
	ROUGHNESS = 1.0;
}
