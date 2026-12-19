// 실사적인 흩뿌린 물건(glb) PBR 재질.
// - PBR(diffuse_burley, specular_schlick_ggx): 나무결·돌 표면·짚 섬유·비닐 광택·눈 결정 등 재질별 거칠기와 미세 노멀
// - 바람 물결(sway): 공간 파동형 돌풍으로 풀·갈대·덤불·나무가 자연스럽게 일렁임
// - 밑동 차폐(AO) + 윗면 겨울 서리(frost) + 식생 역광 투과(BACKLIGHT)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float vc_srgb = 1.0;      // 정점 빛깔이 sRGB 인가(glb 의 재질 그대로)
uniform float sway = 0.0;         // 꼭대기가 움직이는 폭(m, 크기 1 일 때)
uniform float bend_pow = 2.0;     // 높이에 따른 휨(클수록 꼭대기만)
uniform float sway_speed = 1.0;
uniform float h0 = 0.0;           // 그물의 바닥 높이(로컬)
uniform float h1 = 1.0;           // 그물의 높이(로컬)
uniform float ao = 0.45;          // 밑동 그늘의 세기(0~1)
uniform float ao_len = 0.36;      // 밑동 그늘이 닿는 높이(m)
uniform float tip = 0.0;          // 끝을 밝게(풀)

// PBR 재질별 특성(prop_look.gd 가 물건 종류마다 넣음)
uniform sampler2D prop_nm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float rough_val = 0.78;
uniform float spec_val = 0.38;
uniform float norm_amt = 0.22;    // 미세 노멀 세기
uniform vec2 norm_scale = vec2(2.4, 1.4); // 수평/수직 무늬 배율(나무결·짚은 수직으로 길게)
uniform float frost_amt = 0.08;   // 윗면에 살짝 앉은 겨울 서리
uniform float backlight_amt = 0.0;// 풀·갈대·소나무 잎의 햇빛 역광 투과
uniform float grain_tint = 0.12;  // 표면 미세 명암 변화
uniform float crown_grad = 0.16;  // 아래쪽은 그늘지고 위쪽은 밝은 입체감
uniform float foliage_mode = 0.0; // 1.0 이면 겨울 나무·덤불(바늘잎 역광 투과 + 포슬한 눈)
uniform float no_snow_auto = 0.0; // 1.0 이면 밝은 흰 물건(곤포 비닐 등)을 눈 재질로 바꾸지 않음
// 부드러운 빛(GD-0 look-soft. 값은 prop_look.gd 의 GROUND, SOFT)
uniform float ground_n = 0.0;     // 풀: 법선을 위로 기울여 땅과 같은 빛을 받음(바닥보다 짙은 점으로 찍히지 않게)
uniform float soft_n = 0.0;       // 잎 덩이: 법선을 덩이 가운데에서 바깥쪽으로 기울여 각진 면이 한 덩이로 빛을 받음
uniform float soft_c = 0.65;      // 덩이 가운데의 높이(그물 높이의 몫)

varying float hn;
varying float dy;
varying vec3 wpos;
varying vec3 wn_v;
varying vec3 lpos;
varying float inst_hash;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	if (vc_srgb > 0.5 && !OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
	lpos = VERTEX;
	float y = VERTEX.y - h0;
	hn = clamp(y / max(h1, 0.001), 0.0, 1.0);
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	dy = y * sc.y;
	vec3 o = MODEL_MATRIX[3].xyz;
	inst_hash = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);

	if (sway > 0.0) {
		// 공간 파동형 겨울 바람: 들판을 가로지르는 큰 돌풍 물결과 개체별 잔 떨림
		float ph = o.x * 0.42 + o.z * 0.29;
		float loc_ph = o.x * 2.4 + o.z * 1.8;
		float t = TIME * sway_speed;
		float gust = 0.65 + 0.35 * sin(t * 0.65 - ph);
		float k = pow(hn, bend_pow) * sway * sc.y * gust;
		vec3 w = vec3(
			(sin(t * 1.15 + loc_ph) + 0.32 * sin(t * 2.4 + loc_ph * 1.7) + 0.45) * k,
			0.0,
			cos(t * 0.92 + loc_ph) * 0.48 * k
		);
		mat3 m = mat3(MODEL_MATRIX);
		VERTEX += vec3(dot(m[0], w) / (sc.x * sc.x), dot(m[1], w) / (sc.y * sc.y), dot(m[2], w) / (sc.z * sc.z));
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn_v = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// 법선 휘기는 꼭짓점에서 함(꼭짓점 빛깔과 albedo만 보니 조각마다 셀 까닭이 없음. 조각에서 하면 폰 보통의 가꾸는 화면이 4~5% 무거워졌음)
	if (soft_n > 0.0) {
		// 초록 잎만(줄기의 갈색, 벚꽃, 눈은 그대로)
		vec3 c = COLOR.rgb * albedo.rgb;
		float leafy = smoothstep(-0.01, 0.03, c.g - c.r) * (1.0 - smoothstep(0.55, 0.75, dot(c, vec3(0.333))));
		vec3 sph = normalize(mat3(MODEL_MATRIX) * (lpos - vec3(0.0, h0 + h1 * soft_c, 0.0)));
		wn_v = normalize(mix(wn_v, sph, soft_n * leafy));
	}
	if (ground_n > 0.0) {
		wn_v = normalize(mix(wn_v, vec3(0.0, 1.0, 0.0), ground_n));
	}
}

void fragment() {
	vec3 c = COLOR.rgb * albedo.rgb;
	vec3 wn = normalize(wn_v);
	float cam_dist = length(CAMERA_POSITION_WORLD - wpos);
	float detail_fade = 1.0 - smoothstep(22.0, 68.0, cam_dist);

	// 흰 눈이 얹힌 정점(소나무 눈·지붕 눈 등)은 눈 재질로 자동 분기
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float sat = (max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b))) / max(lum, 0.001);
	float is_snow_v = smoothstep(0.55, 0.78, lum) * (1.0 - smoothstep(0.10, 0.24, sat)) * (1.0 - no_snow_auto);

	// 개체별 자연스러운 미세 색조 변화(완전히 똑같은 복제물 느낌 제거)
	c *= mix(0.92, 1.08, inst_hash);

	// 트리플래너 스타일 미세 표면 결(나무껍질·판자·돌·짚)
	vec2 uv_a = vec2((lpos.x + lpos.z) * norm_scale.x, lpos.y * norm_scale.y);
	vec2 uv_b = vec2(wpos.x * 0.7 + wpos.z * 0.7, wpos.y * 0.9);
	vec3 nm_s = texture(prop_nm, uv_a).rgb;
	vec2 nm_xy = (nm_s.xy * 2.0 - 1.0) * norm_amt * detail_fade;
	float micro_g = nm_s.x - 0.5;
	c *= 1.0 + micro_g * grain_tint * 2.0 * (1.0 - is_snow_v * 0.65);

	// 접선 공간 근사로 월드 노멀 흔듦
	vec3 up_ref = abs(wn.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 tang = normalize(cross(up_ref, wn));
	vec3 bitang = cross(wn, tang);
	vec3 wnorm = normalize(wn + tang * nm_xy.x + bitang * nm_xy.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);

	// 윗면에 살짝 앉은 겨울 서리(하얀 눈이 아닌 물건의 위쪽 면)
	if (frost_amt > 0.001) {
		float f_noise = texture(prop_nm, uv_b * 1.4).x;
		float up_mask = smoothstep(0.58, 0.94, wnorm.y + (f_noise - 0.5) * 0.22);
		vec3 frost_col = vec3(0.84, 0.87, 0.93);
		c = mix(c, frost_col, up_mask * frost_amt * (1.0 - is_snow_v));
	}

	// 밑동 차폐(AO) + 높이별 입체감(아래는 깊고 위는 햇빛 받음) + 풀 끝 밝기
	float base_ao = mix(1.0 - ao, 1.0, smoothstep(0.0, max(ao_len, 0.02), dy));
	float crown = mix(1.0 - crown_grad, 1.0 + crown_grad * 0.35, hn);
	c *= (0.45 + 0.55 * base_ao) * crown * (1.0 + tip * hn);

	// 눈 얹힌 정점은 조금 더 매끈하고 맑은 겨울 빛, 나머지는 물건별 거칠기
	// 겨울 나무(foliage_mode > 0.5)의 눈은 포슬한 무광으로, 바늘잎은 햇빛이 비쳐 들게 분리
	float snow_rough = mix(0.44, 0.82, foliage_mode);
	float snow_spec = mix(0.54, 0.24, foliage_mode);
	float r = mix(rough_val + micro_g * 0.14, snow_rough + micro_g * 0.08 * foliage_mode, is_snow_v);
	float sp = mix(spec_val, snow_spec, is_snow_v);

	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.12, 0.98);
	SPECULAR = sp;
	AO = mix(base_ao, 1.0, 0.15) * mix(0.84, 1.0, nm_s.x);
	// 식생 역광 투과(갈대·풀·덤불·소나무 잎) 및 눈의 은은한 푸른 산란
	vec3 bl = mix(c * backlight_amt * 1.4, vec3(0.14, 0.18, 0.25), is_snow_v * 0.7);
	if (foliage_mode > 0.5) {
		float is_needle = smoothstep(0.01, 0.06, c.g - c.r) * (1.0 - is_snow_v);
		vec3 needle_bl = c * vec3(1.22, 1.32, 0.92) * backlight_amt * 2.1;
		vec3 twig_bl = c * backlight_amt * 0.55;
		vec3 snow_bl = vec3(0.18, 0.21, 0.28) * 0.85;
		bl = mix(mix(twig_bl, needle_bl, is_needle), snow_bl, is_snow_v);
	}
	BACKLIGHT = bl;
}
