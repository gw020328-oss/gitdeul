// 땅 셰이더의 몸(terrain.gdshader 와 tend_ring.gdshader 가 함께 씀). 설명은 terrain.gdshader 맨 위.
// TEND_LITE 를 정하면(가꾸는 화면의 둘레, GD-0) 잔결 한 장, 법선 요철 넷, 눈의 반짝임, 눈의 푸른 산란을 뺀 가벼운 셈. 빛깔의 셈은 같아서 판 그물과 둘레 조각 사이에 이음매가 거의 없음
uniform float unit = 2.7;
uniform float water_level = -0.135;      // 미터 (땅 단위 -0.05)
uniform float ruts = 1.0;                 // 둑길의 바퀴 자국을 그리나(들녘 1)
uniform float road_u = 6.26;              // 둘째 둑길의 자리(땅 단위)
uniform float view_ca = 0.825;
uniform float view_sa = -0.565;
uniform vec3 wet_color : source_color = vec3(0.28, 0.24, 0.20);
uniform vec3 rut_color : source_color = vec3(0.30, 0.25, 0.19);
uniform vec3 warm_tint : source_color = vec3(1.02, 0.96, 0.88);
uniform vec3 cool_tint : source_color = vec3(0.91, 0.93, 0.99);
uniform vec3 snow_color : source_color = vec3(0.95, 0.955, 0.975);
uniform float fade_on = 0.0;
uniform float fade_r0 = 11.7;             // 미터
uniform float fade_r1 = 19.3;
uniform vec3 fade_color : source_color = vec3(0.95, 0.86, 0.76);

uniform sampler2D ground_nm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_det : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(-0.8, 0.4, 0.3);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.82);
uniform float sun_energy = 2.0;
// 위에서 본 땅(GD-0): 눕고 엉킨 마른 풀 깔개와 부드러운 눈 가장자리. 들녘만 1, 다른 구역은 0(예전 그대로)
uniform float thatch = 0.0;
uniform float snow_soft = 0.0;
uniform float straw_tile = 2.2;           // 깔개 한 장의 크기(m)
uniform sampler2D straw_tex : filter_linear_mipmap, repeat_enable;
// 풀 깔개의 빛깔(기본은 들녘의 마른 풀. 숲과 냇가는 새 풀빛): 풀잎 갈래 0과 1의 빛깔 곱, 풀잎 밝기의 아래와 위
uniform vec3 thatch_tone0 = vec3(0.90, 0.93, 0.99);
uniform vec3 thatch_tone1 = vec3(1.10, 1.00, 0.80);
uniform float thatch_lo = 0.52;
uniform float thatch_hi = 1.32;
// 세 구역의 땅(GD-0). 0 이면 들녘(예전 그대로). 1 숲 바닥(꼭짓점 알파가 풀이 덮는 정도, 1 - 알파가 낙엽과 이끼와 흙),
// 2 냇가(풀 깔개 사이의 들꽃 점, 물가의 자갈과 젖은 흙). 셈은 이미 읽은 땅 무늬(ground_det)와 꼭짓점 값뿐이라 폰에서도 거의 들지 않음
uniform float zone_floor = 0.0;
uniform float floor_shade = 0.22;         // 숲 바닥의 넓은 그늘(나무 갓 아래 어두운 땅) 세기
uniform float floor_tend_shade = 0.18;    // 가꾸는 화면에서 둘레 숲 바닥에 더하는 그늘(둘레 나무를 숨기므로)
uniform float bloom = 0.0;                // 냇가 풀밭의 들꽃 점 세기
// 폰의 가벼운 길에서 풀 깔개 무늬를 읽는 수. 1 이면 들녘처럼(폰 판 두 장, 가꾸는 화면 둘레 한 장). 0 이면 폰 판 한 장, 둘레는 읽지 않음(숲과 냇가. 폰을 무겁게 하지 않게)
uniform float straw_lite = 1.0;

// 촘촘한 질감(GD-0 rich): 물건과 같은 재질 그림 묶음(assets/textures/rich)의 언 흙(7)과 눈(6)을 가까운 땅에 입힘. 0 이면 예전 그대로(들녘만 켬, 폰 낮음은 끔)
uniform float rich_ground = 0.0;
uniform sampler2DArray rich_alb : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rich_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
// 다른 구역의 촘촘한 질감(GD-46 세 구역, 12월 20일). 바탕 값은 들녘의 값이라 들녘은 그대로
uniform float rich_soil_pow = 1.7;        // 가까운 흙 무늬의 세기(들녘의 언 흙 1.7)
uniform vec3 rich_soil_tone = vec3(1.05, 0.88, 0.7);   // 풀 포기 사이로 드러난 흙의 빛깔 쪽
uniform vec3 rich_tuft_dark = vec3(0.72, 0.56, 0.42);  // 풀 무리의 빛깔: 짙은 무리
uniform vec3 rich_tuft_light = vec3(1.0, 0.92, 0.72);  // 옅은 무리
uniform vec3 rich_tuft_pale = vec3(1.04, 0.97, 0.86);  // 바랜 무리
uniform float rich_soil_mix = 0.55;      // 포기 사이 흙: 흙빛 쪽으로 섞는 몫
uniform float rich_soil_dark = 0.62;     // 포기 사이 흙의 밝기
uniform vec2 rich_blade = vec2(0.62, 1.45);  // 잎의 어둡고 밝음
uniform float rich_foot = 0.55;          // 포기 발치의 그늘
uniform float rich_tuft_k = 1.0;         // 가까운 땅을 풀 포기로 바꾸는 몫(봄 풀밭은 반쯤만. 풀 깔개의 잎결이 남게)
uniform float rich_stream = 0.0;          // 봄 냇가(1): 물가와 냇바닥의 냇돌 자갈(층 11), 물가의 젖은 띠, 둑 비탈의 젖은 흙
uniform float rich_forest = 0.0;          // 여름 숲(1): 숲 바닥의 낙엽(층 17)과 이끼 방석(층 18). 낙엽 결과 이끼 덩이가 예전 무늬를 바꿈
uniform vec3 rich_litter_tone = vec3(1.0);   // 낙엽 층에 곱하는 빛깔

varying vec3 wpos;
varying vec3 wn_v;

#include "res://world/ground_detail.gdshaderinc"
#include "res://world/tend_land.gdshaderinc"

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 눈 잡음: WorldNoise 의 해시 표(hash_lut)를 읽어 CPU snow_at 과 같은 경계를 유지
uniform sampler2D hash_lut : filter_nearest, repeat_disable;
float lut_h(vec2 i) {
	ivec2 q = clamp(ivec2(i) + ivec2(256), ivec2(0), ivec2(511));
	return texelFetch(hash_lut, q, 0).r;
}
float vn_lut(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(lut_h(i), lut_h(i + vec2(1.0, 0.0)), f.x), mix(lut_h(i + vec2(0.0, 1.0)), lut_h(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

#ifdef TEND_LITE
// 가벼운 판: 눈 잡음(해시 표 열두 번 읽기)을 꼭짓점에서 셈해 넘김. 둘레 그물의 꼭짓점 사이(0.4m 남짓)는 곧게 이어짐
varying float v_snow_fbm;
#endif
#if defined(TEND_LITE) || defined(PH_VERT_TINT)
// 넓은 빛깔 변화와 얼룩(ground_detail 의 얼룩 몫)도 꼭짓점에서. 둘 다 2m 넘는 크기라 꼭짓점 사이가 곧아도 티가 나지 않음.
// 폰 땅(PH_VERT_TINT, terrain_phone.gdshader)도 이것만 꼭짓점으로 옮기고 나머지는 판과 같이 화소마다 셈함. 화소마다의 해시 잡음(sin 여덟 번과 해시 스무 번)이 폰 걷는 화면 땅 셈의 가장 큰 몫이었음(GD-0 폰 단계 되돌리기)
varying vec3 v_tint;
#endif

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn_v = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
#if defined(TEND_LITE) || defined(PH_VERT_TINT)
	float big = vn(wpos.xz / 26.0) * 0.65 + vn(wpos.xz / 11.0 + 7.0) * 0.35;
	v_tint = mix(cool_tint, warm_tint, smoothstep(0.22, 0.78, big)) * ground_blotch(wpos.xz);
#endif
#ifdef TEND_LITE
	vec2 su = wpos.xz / unit * 0.9 + vec2(3.0, 7.0);
	v_snow_fbm = UV.y > -0.6 ? vn_lut(su) * 0.5 + vn_lut(su * 2.1 + vec2(7.0, 3.0)) * 0.3 + vn_lut(su * 4.3 + vec2(1.0, 5.0)) * 0.2 : 0.0;
#endif
}

void fragment() {
	vec3 c = to_linear(COLOR.rgb);
	vec3 n_base = normalize(wn_v);
	float cam_dist = length(CAMERA_POSITION_WORLD - wpos);
	float detail_fade = grain * (1.0 - smoothstep(18.0, 58.0, cam_dist));

	// 밉맵 절차 텍스처 샘플(큰 토양 얼룩 + 중간 흙·자갈 + 가까운 마른풀·모래알 미세 결)
	vec4 det_far = texture(ground_det, wpos.xz * 0.14);
	vec4 det_near = texture(ground_det, wpos.xz * 0.68);
#ifdef TEND_LITE
	vec4 det_fine = vec4(0.5);
	vec2 nm_far = vec2(0.0);
	vec2 nm_near = vec2(0.0);
	vec2 nm_fine = vec2(0.0);
#else
	vec4 det_fine = texture(ground_det, wpos.xz * 2.15);
	vec2 nm_far = texture(ground_nm, wpos.xz * 0.16).xy * 2.0 - 1.0;
	vec2 nm_near = texture(ground_nm, wpos.xz * 0.78).xy * 2.0 - 1.0;
	vec2 nm_fine = texture(ground_nm, wpos.xz * 2.35).xy * 2.0 - 1.0;
#endif

	// 마른 풀 깔개: 두 방향으로 놓은 두 장을 넓은 얼룩으로 섞어 되풀이가 보이지 않게 함(R 밝기, G 덮음, B 빛깔 갈래)
	vec4 st = vec4(0.55, 0.8, 0.6, 1.0);
	if (thatch + snow_soft > 0.0) {
#ifdef TEND_LITE
		if (straw_lite > 0.5) {
			st = texture(straw_tex, wpos.xz / straw_tile);
		}
#else
		vec4 s1 = texture(straw_tex, wpos.xz / straw_tile);
#ifdef PH_VERT_TINT
		if (straw_lite < 0.5) {
			st = s1;
		} else {
#endif
		vec2 q2 = vec2(wpos.x * 0.47 - wpos.z * 0.88, wpos.x * 0.88 + wpos.z * 0.47) / (straw_tile * 1.63) + vec2(0.37, 0.71);
		vec4 s2 = texture(straw_tex, q2);
		st = mix(s1, s2, smoothstep(0.32, 0.68, det_far.a));
#ifdef PH_VERT_TINT
		}
#endif
#endif
	}

	// 눈: CPU 해시 표 경계에 고주파 바람결 요철을 더해 또렷하고 자연스러운 눈더미 가장자리 생성
	float sn = 0.0;
	float melt = 0.0;
	float snow_edge = 0.0;
	float sv_k = 0.0;
	if (UV.y > -0.6) {
		vec2 su = wpos.xz / unit * 0.9 + vec2(3.0, 7.0);
#ifdef TEND_LITE
		float fbm = v_snow_fbm;
#else
		float fbm = vn_lut(su) * 0.5 + vn_lut(su * 2.1 + vec2(7.0, 3.0)) * 0.3 + vn_lut(su * 4.3 + vec2(1.0, 5.0)) * 0.2;
#endif
		float edge_warp = (det_near.r - 0.5) * 0.062 + (det_fine.r - 0.5) * 0.024 + (det_far.g - 0.5) * 0.034;
		float sv = UV.y + fbm + edge_warp;
		sn = smoothstep(0.525, 0.562, sv);
		melt = smoothstep(0.450, 0.532, sv) * (1.0 - sn);
		snow_edge = smoothstep(0.515, 0.552, sv) * (1.0 - smoothstep(0.552, 0.600, sv));
		if (snow_soft > 0.0) {
			// 부드러운 가장자리: 넓은 띠 안에서 풀잎이 얇은 눈을 뚫고 나오고 눈이 군데군데 끊김(오려 붙인 듯한 선이 없게).
			// 가운데(0.545)는 CPU snow_at 의 경계와 같게 둠
			float sv2 = sv + (det_near.g - 0.5) * 0.04;
			sv_k = sv2;
			float core = smoothstep(0.49, 0.60, sv2);
			float band = core * (1.0 - core) * 4.0;
			float brk = (0.8 - st.g) * 0.75 + (det_fine.r - 0.5) * 0.55 + (det_near.r - 0.5) * 0.35;
			float soft_sn = smoothstep(0.12, 0.88, core + brk * band);
			sn = mix(sn, soft_sn, snow_soft);
			melt = mix(melt, smoothstep(0.40, 0.53, sv2) * (1.0 - sn), snow_soft);
			snow_edge = mix(snow_edge, band * 0.6, snow_soft);
		}
	}

	// 넓고 자연스러운 대지 색 변화 + ground_detail 얼룩
#ifdef TEND_LITE
	c *= v_tint;
#elif defined(PH_VERT_TINT)
	// 잔결(가까운 곳만)은 해시 잡음 대신 이미 읽은 땅 무늬(0.6m 결 + 0.3m 결)로. 세기와 사라지는 거리는 ground_detail 과 같음
	c *= v_tint;
	if (detail > 0.0) {
		float near_k = grain * (1.0 - smoothstep(0.08, 0.22, length(fwidth(wpos.xz))));
		c *= 1.0 + (det_far.r * 0.6 + det_near.a * 0.4 - 0.5) * 0.13 * detail * near_k;
	}
#else
	float big = vn(wpos.xz / 26.0) * 0.65 + vn(wpos.xz / 11.0 + 7.0) * 0.35;
	c *= mix(cool_tint, warm_tint, smoothstep(0.22, 0.78, big));
	c = ground_detail(c, wpos.xz);
#endif

	// 흙·마른 풀바닥·잔자갈 다층 결: 한 빛깔의 매끈한 면이 남지 않게 3단계 스케일 합성
	vec2 p_u = wpos.xz / unit;
	float u_ax = p_u.x * view_ca + p_u.y * view_sa;
	float v_ax = -p_u.x * view_sa + p_u.y * view_ca;
	float path = UV.x;
	// 마른 겨울풀·검불이 깔린 흙바닥과 어두운 맨흙 패치가 자연스럽게 뒤섞임
	float earth_patch = smoothstep(0.32, 0.74, det_far.a * 0.65 + det_near.r * 0.35);
	vec3 dark_soil = c * vec3(0.68, 0.64, 0.58);
	vec3 dry_litter = c * vec3(1.06, 1.03, 0.94);
	c = mix(dark_soil, dry_litter, earth_patch);
	// 고운 흙 알갱이와 잔자갈 반점(가까운 곳에서 또렷하게)
	float pebble = smoothstep(0.72, 0.90, det_fine.b);
	float soil_grain = (det_near.r - 0.5) * 0.28 + (det_fine.r - 0.5) * 0.22;
	c *= 1.0 + soil_grain * (0.45 + 0.55 * detail_fade);
	c = mix(c, c * vec3(0.84, 0.86, 0.90) + vec3(0.03), pebble * (0.28 + 0.42 * path) * detail_fade);
	// 언 흙: 흙덩이, 잔돌, 금, 짚 부스러기(가까운 곳만. 1.4m 에 한 장)
	float rich_k = 0.0;
	float rich_far = 0.0;
	vec4 rs_a = vec4(0.5);
	vec4 rs_n = vec4(0.5, 0.5, 0.5, 1.0);
#ifndef TEND_LITE
	if (rich_ground > 0.0) {
		rich_k = rich_ground * (1.0 - smoothstep(16.0, 36.0, cam_dist));
		// 가꾸는 화면은 위에서 멀리 보므로, 평균 빛깔을 지키는 가벼운 무늬(풀 포기, 논의 줄, 눈 더미 그늘)만 더 멀리까지(rich_far)
		float rk_far = mix(36.0, 110.0, tend_on);
		rich_far = rich_ground * (1.0 - smoothstep(rk_far * 0.45, rk_far, cam_dist));
		if (rich_k > 0.001) {
			rs_a = texture(rich_alb, vec3(wpos.xz / 1.4, 7.0));
			rs_n = texture(rich_nrm, vec3(wpos.xz / 1.4, 7.0));
			c = mix(c, c * pow(rs_a.rgb * 2.0, vec3(rich_soil_pow)), rich_k);
		}
	}
#endif

#ifdef TEND_LITE
	// 가꾸는 화면 둘레(폰, 둘째 판): 풀 포기 층을 한 번 읽어 흐린 둘레에 포기와 흙의 결
	if (rich_ground > 0.0 && thatch > 0.0) {
		vec4 tl = texture(rich_alb, vec3(wpos.xz / 2.4, 9.0));
		float cl = smoothstep(0.12, 0.5, tl.r);
		c *= mix(0.9, mix(0.92, 1.25, tl.g), cl) * (1.0 - tl.b * 0.18 * (1.0 - cl)) * 1.02;
	}
#endif
	// 숲 바닥(GD-0 세 구역의 땅): 풀이 덮지 않은 곳(1 - 꼭짓점 알파)에 낙엽, 이끼, 드러난 흙이 1.5~7m 덩이로 섞이고,
	// 가까이는 낙엽 한 장 한 장(세포 무늬)이 밝고 어둡게 갈림. 넓은 그늘 얼룩은 나무 갓 아래 어두운 땅
	vec2 rf_tilt = vec2(0.0);
	float rf_ao = 1.0;
	float rf_moss = 0.0;
	if (zone_floor > 0.5 && zone_floor < 1.5) {
		float lit = 1.0 - clamp(COLOR.a, 0.0, 1.0);
		if (lit > 0.002) {
			float pa = det_far.a * 0.55 + det_near.r * 0.3 + det_far.r * 0.15;
			float moss = smoothstep(0.5, 0.64, det_far.g * 0.6 + det_near.a * 0.4);
			float bare = 1.0 - smoothstep(0.33, 0.43, pa);
			vec3 fl = c * mix(vec3(0.9, 0.9, 0.92), vec3(1.16, 1.02, 0.82), smoothstep(0.3, 0.7, det_near.r));
			fl = mix(fl, c * vec3(0.8, 1.16, 0.66), moss * 0.8);
			fl = mix(fl, c * vec3(0.62, 0.55, 0.5), bare * 0.75);
			// 낙엽 한 장 한 장(가까운 곳만 또렷이)
			float leaf = det_near.b;
			fl *= 1.0 + (leaf - 0.5) * (0.22 + 0.3 * detail_fade) * (1.0 - moss * 0.6);
			fl = mix(fl, fl * vec3(1.2, 0.92, 0.62), smoothstep(0.8, 0.95, leaf) * 0.5 * (1.0 - moss));
			// 여름 숲(GD-46 세 구역): 가까운 바닥은 낙엽이 겹겹이 쌓인 층과 이끼 방석 층으로. 드러난 흙은 언 흙 층(7)이 이미 입힘
			if (rich_forest > 0.5 && rich_k > 0.001) {
				vec4 la = texture(rich_alb, vec3(wpos.xz / 1.1, 17.0));
				vec4 ln = texture(rich_nrm, vec3(wpos.xz / 1.1, 17.0));
				vec4 ma = texture(rich_alb, vec3(wpos.xz / 0.6, 18.0));
				vec4 mn = texture(rich_nrm, vec3(wpos.xz / 0.6, 18.0));
				float mk = smoothstep(0.5, 0.66, det_far.g * 0.6 + det_near.a * 0.4) * 0.85;
				// 낙엽은 바닥의 밝기에 갈잎 빛깔(바닥 빛깔의 풀빛을 덜 받게)
				float c_l = dot(c, vec3(0.2126, 0.7152, 0.0722));
				vec3 lc = mix(c, vec3(c_l) * vec3(1.18, 0.98, 0.72), 0.65) * la.rgb * 2.0 * rich_litter_tone;
				vec3 mc = c * ma.rgb * 2.0 * vec3(0.78, 1.12, 0.6);
				vec3 rf = mix(lc, mc, mk);
				rf = mix(rf, c * vec3(0.62, 0.55, 0.5), bare * 0.6);
				fl = mix(fl, rf, rich_k);
				rf_tilt = mix((ln.xy * 2.0 - 1.0) * 1.2, (mn.xy * 2.0 - 1.0) * 1.0, mk) * rich_k * lit;
				rf_ao = mix(1.0, mix(ln.a, mn.a, mk), rich_k * lit);
				rf_moss = mk * rich_k * lit;
			}
			// 나무 갓 아래 그늘: 2~5m 얼룩. 가꾸는 화면에서는 둘레의 나무를 숨기므로 조금 더 짙게
			float shade = smoothstep(0.36, 0.72, det_far.a * 0.6 + det_far.r * 0.4);
			fl *= 1.0 - shade * (floor_shade + floor_tend_shade * tend_on) * lit;
			c = mix(c, fl, lit);
		}
	}

	// 냇가(zone_floor 2): 풀이 하나도 없는 곳(꼭짓점 알파 0.1 아래. 물가의 자갈밭과 냇바닥)은 자갈(세포 무늬 한 칸이 자갈 한 알. 잿빛, 누런빛, 붉은 밤빛이 섞임).
	// 갈아 놓은 밭과 물 댄 논은 알파를 0.14 쯤으로 두어 자갈이 되지 않음
	if (zone_floor > 1.5) {
		float gz = (1.0 - smoothstep(0.0, 0.1, COLOR.a)) * (1.0 - smoothstep(0.3, 0.7, wpos.y - water_level));
		if (gz > 0.002) {
			float pb = det_near.b;
			vec3 peb = c * mix(vec3(0.78, 0.77, 0.76), vec3(1.22, 1.16, 1.06), pb);
			peb = mix(peb, peb * vec3(1.12, 0.9, 0.76), smoothstep(0.72, 0.9, det_far.b) * 0.7);
			peb *= 1.0 - (1.0 - smoothstep(0.0, 0.12, abs(fract(pb * 7.0) - 0.5))) * 0.12 * detail_fade;
			c = mix(c, peb, gz * (0.55 + 0.45 * detail_fade));
		}
	}
	// 봄 냇가의 촘촘한 질감(GD-46): 물가와 냇바닥은 물에 닳은 둥근 자갈(층 11, 0.9m 에 한 장), 물에 닿는 띠는 젖어 짙고 번들거림,
	// 둑의 가파른 비탈은 풀이 덜 덮인 젖은 흙. 가꾸는 화면의 가벼운 판(TEND_LITE)은 rich_k 가 0 이라 셈하지 않음
	float rs_wet = 0.0;
	vec2 rs_tilt = vec2(0.0);
	float rs_gao = 1.0;
	if (rich_stream > 0.5 && rich_k > 0.001) {
		float wy = wpos.y - water_level;
		float gz2 = (1.0 - smoothstep(0.0, 0.12, COLOR.a)) * (1.0 - smoothstep(0.3, 0.7, wy));
		if (gz2 > 0.002) {
			vec2 gq = wpos.xz / 0.9 + (det_far.rg - 0.5) * 0.3;
			vec4 ga = texture(rich_alb, vec3(gq, 11.0));
			vec4 gn = texture(rich_nrm, vec3(gq, 11.0));
			float lum_g = dot(c, vec3(0.2126, 0.7152, 0.0722));
			vec3 gc = mix(c, vec3(lum_g) * vec3(1.04, 1.0, 0.94), 0.5) * ga.rgb * 2.0;
			c = mix(c, gc, gz2 * rich_k);
			rs_tilt += (gn.xy * 2.0 - 1.0) * 1.3 * gz2 * rich_k;
			rs_gao = mix(1.0, gn.a, gz2 * rich_k);
		}
		// 물에 닿는 띠(물 위 4cm 남짓)와 물속: 젖어 짙음. 풀이 덮은 곳은 빼고 드러난 물가만(둔치가 물 높이와 거의 같아 높이만으로 고르면 풀밭에 등고선 무늬가 생겼음)
		rs_wet = (1.0 - smoothstep(0.0, 0.04, wy)) * (1.0 - smoothstep(0.25, 0.7, COLOR.a)) * rich_k;
		// 둑의 가파른 비탈: 풀이 덜 덮인 젖은 흙(흙 층 7의 무늬)
		float bank_k = (1.0 - smoothstep(0.62, 0.86, n_base.y)) * smoothstep(-0.05, 0.1, wy) * (1.0 - smoothstep(0.9, 1.6, wy)) * rich_k;
		if (bank_k > 0.002) {
			vec2 bq = abs(n_base.x) > abs(n_base.z) ? wpos.zy : wpos.xy;
			vec4 ba = mix(texture(rich_alb, vec3(bq / 0.9, 7.0)), texture(rich_alb, vec3(wpos.xz / 0.9, 7.0)), smoothstep(0.45, 0.75, n_base.y));
			float lum_b = dot(c, vec3(0.2126, 0.7152, 0.0722));
			vec3 bc = vec3(lum_b) * vec3(0.92, 0.78, 0.6) * 0.8 * pow(ba.rgb * 2.0, vec3(1.3));
			c = mix(c, bc, bank_k * 0.75);
			rs_wet = max(rs_wet, bank_k * 0.35);
		}
		c *= mix(1.0, 0.62, rs_wet);
		c = mix(c, c * vec3(0.96, 1.0, 1.04), rs_wet * 0.3);
	}

	// 논바닥 수확 뒤 얕은 고랑결(길 밖의 들판에 은은하게). 세 구역의 땅(zone_floor)에는 없음
	float furrow_mask = (1.0 - smoothstep(0.1, 0.45, path)) * (1.0 - sn) * detail_fade * step(zone_floor, 0.5);
	float furrow_phase = u_ax * 11.5 + (det_far.r - 0.5) * 1.4;
	float furrow = sin(furrow_phase);
	c *= 1.0 + furrow * 0.055 * furrow_mask;

	// 마른 풀 깔개(들녘): 덮는 정도(꼭짓점 알파)가 낮아질수록 촘촘한 무더기만 남아 흙 위에 풀 부스러기로 흩어짐.
	// 길, 물가의 젖은 흙에는 덜 덮음. 평균 밝기는 칸 빛깔 그대로라 가꾸는 화면에서 칸의 갈래가 그대로 읽힘
	float blade_ao = 1.0;
	float thatch_w = 0.0;
	float tuft_k = 0.0;
	vec4 tf_n = vec4(0.5, 0.5, 0.0, 1.0);
	if (thatch > 0.0) {
		float wv0 = wpos.y - water_level + (det_near.r - 0.5) * 0.055;
		float cov_base = clamp(COLOR.a, 0.0, 1.0) * (1.0 - smoothstep(0.25, 0.8, path));
		float cov = cov_base * smoothstep(0.02, 0.2, wv0);
		float dens = st.g * 0.55 + det_near.a * 0.45;
		thatch_w = smoothstep(1.0 - cov - 0.05, 1.0 - cov + 0.30, dens + 0.15) * thatch;
		vec3 tone = mix(thatch_tone0, thatch_tone1, st.b);
		vec3 straw_c = c * mix(thatch_lo, thatch_hi, st.r) * tone;
		vec3 c_bare = c;
		c = mix(c, straw_c, thatch_w);
		blade_ao = mix(1.0, mix(0.78, 1.0, st.g), thatch_w);
#ifndef TEND_LITE
		// 촘촘한 질감(둘째 판): 가까운 땅은 깔개 대신 마른 풀 포기. 포기 사이로 언 흙과 누운 검불이 드러나고 포기 발치는 짙음
		if (rich_far > 0.001) {
			// 봄 냇가는 둔치가 물 높이와 거의 같아, 물가에서 덮음을 줄이면 풀밭에 등고선 무늬로 흙이 드러남. 냇가는 물 높이로 줄이지 않음
			float cov_r = mix(cov, cov_base, rich_stream);
			float far_only = max(rich_far - rich_k, 0.0);
			vec3 c_th = c;
			vec2 tq = wpos.xz / 2.4 + (det_far.rg - 0.5) * 0.35;
			vec4 tf_a = texture(rich_alb, vec3(tq, 9.0));
			tf_n = texture(rich_nrm, vec3(tq, 9.0));
			float lum_b = dot(c_bare, vec3(0.2126, 0.7152, 0.0722));
			vec3 soil_c = mix(c_bare, vec3(lum_b) * rich_soil_tone, rich_soil_mix) * rich_soil_dark;
			float clump = smoothstep(0.12, 0.5, tf_a.r) * smoothstep(0.08, 0.4, cov_r);
			float lit = tf_a.a * smoothstep(0.0, 0.25, cov_r);
			// 풀 무리의 빛깔(winter_grass.gdshader 의 patch_v 와 같은 셈): 짙은 밤빛 무리, 옅은 짚빛, 바랜 은빛
			float pv = clamp((vn(wpos.xz * 0.55) * 0.7 + vn(wpos.xz * 1.3 + 5.0) * 0.3 - 0.5) * 2.2 + 0.5, 0.0, 1.0);
			vec3 gc = c_bare * tone;
			vec3 g_l = vec3(dot(gc, vec3(0.2126, 0.7152, 0.0722)));
			vec3 g_pick = mix(gc * rich_tuft_dark, gc, smoothstep(0.15, 0.4, pv));
			g_pick = mix(g_pick, mix(gc, rich_tuft_light * g_l * 1.5, 0.3), smoothstep(0.5, 0.68, pv));
			g_pick = mix(g_pick, mix(gc, g_l * rich_tuft_pale * 1.12, 0.45), smoothstep(0.88, 0.98, pv));
			vec3 blade = g_pick * mix(rich_blade.x, rich_blade.y, tf_a.g);
			vec3 rc = mix(soil_c, g_pick * 0.85, lit * 0.75);
			rc = mix(rc, blade, clump);
			rc *= 1.0 - tf_a.b * rich_foot * (1.0 - clump * 0.5);
			// 논(덮음 0.8): 벼를 벤 자리. 그루터기 줄(0.3m, field/zone.gd 의 _stub_rows 와 같은 쪽)과 나란히 1.5m 마다 누운 볏짚 줄(_windrows)
			float paddy_k = 1.0 - smoothstep(0.015, 0.04, abs(COLOR.a - 0.8));
			float c_th_paddy = 0.0;
			float c_th_mul = 1.0;
			if (paddy_k > 0.001) {
				float um = u_ax * unit;
				float vm = v_ax * unit;
				float wr_d = abs(fract(vm / 1.5) - 0.5) * 1.5 + (det_near.r - 0.5) * 0.07 + (tf_a.r - 0.5) * 0.05;
				float windrow = 1.0 - smoothstep(0.14, 0.24, wr_d);
				float row = abs(fract(vm / 0.3 + 0.5) - 0.5);
				float plant = abs(fract(um / 0.22 + floor(vm / 0.3) * 0.37) - 0.5);
				float r_aa = 1.0 - smoothstep(0.03, 0.09, fwidth(vm));
				float stub = (1.0 - smoothstep(0.08, 0.2, row)) * (1.0 - smoothstep(0.18, 0.34, plant)) * r_aa;
				vec3 rp = soil_c * mix(0.72, 0.9, det_near.r);
				rp = mix(rp, gc * mix(0.7, 1.05, tf_a.g), stub * 0.8 + (1.0 - r_aa) * 0.25);
				rp = mix(rp, gc * vec3(1.08, 1.02, 0.9) * mix(1.05, 1.5, tf_a.g), windrow);
				rp *= 1.0 - (1.0 - smoothstep(0.17, 0.26, wr_d)) * (1.0 - windrow) * 0.25;
				rc = mix(rc, rp, paddy_k);
				clump = mix(clump, windrow, paddy_k);
				// 먼 곳: 깔개 빛깔 그대로에 짚 줄은 밝게, 그 사이는 짙게
				float far_p = far_only * paddy_k;
				c_th_paddy = far_p;
				c_th_mul = mix(0.78, 1.32, windrow) * (1.0 + (stub - 0.3) * 0.12);
			}
			tuft_k = rich_k * smoothstep(0.02, 0.2, cov_r) * rich_tuft_k;
			c = mix(c, rc, tuft_k);
			c *= mix(1.0, c_th_mul, c_th_paddy);
			// 먼 곳(가꾸는 화면): 깔개 빛깔에 포기의 밝고 어두움만(평균은 그대로)
			c *= 1.0 + ((clump - 0.35) * 0.4 - tf_a.b * 0.12) * far_only * smoothstep(0.02, 0.2, cov_r);
			thatch_w = mix(thatch_w, clump, tuft_k);
			blade_ao = mix(blade_ao, tf_n.a, tuft_k);
		}
#endif
	}
	// 냇가 풀밭의 들꽃(bloom): 꽃이 모인 무리(3~7m 얼룩)에서만 노랑(민들레), 하양(냉이), 보라(제비꽃) 점이 풀 위에 핌.
	// 멀리서는 점이 사라지는 대신 무리 자리가 조금 노랗고 밝게 보임
	if (bloom > 0.0) {
		float grove_f = smoothstep(0.56, 0.74, det_far.a * 0.65 + det_far.r * 0.35) * thatch_w;
		if (grove_f > 0.002) {
			float pick = det_far.b;
			vec3 fcol = pick < 0.45 ? vec3(0.95, 0.72, 0.12) : (pick < 0.8 ? vec3(0.93, 0.92, 0.86) : vec3(0.55, 0.45, 0.85));
			float spot = smoothstep(0.9, 0.96, det_near.b) * (0.35 + 0.65 * detail_fade);
			c = mix(c, c * mix(vec3(1.0), vec3(1.12, 1.08, 0.86), 0.5), grove_f * 0.35 * bloom);
			c = mix(c, fcol, spot * grove_f * bloom);
		}
	}

	// 미세 노멀 누적(월드 xz 기울기): 3단계 흙덩이·잔자갈 요철
	vec2 tilt = (nm_far * 0.20 + nm_near * 0.32 * detail_fade + nm_fine * 0.24 * detail_fade) * (0.65 + 0.35 * detail);
	// 언 흙의 요철(풀 깔개가 덮은 곳은 덜)
	tilt += (rs_n.xy * 2.0 - 1.0) * 1.0 * rich_k * (1.0 - thatch_w * 0.6);
	tilt += rs_tilt;
	tilt += rf_tilt;
	// 논고랑 법선 미세 기울기
	vec2 u_dir = vec2(view_ca, view_sa);
	tilt += u_dir * cos(furrow_phase) * 0.09 * furrow_mask;
	// 풀잎마다 다른 기울기(햇빛을 받는 잎과 그늘진 잎이 갈림)
	tilt += vec2(st.b - 0.6, st.r - 0.55) * 0.22 * thatch_w * detail_fade * (1.0 - tuft_k);
	// 풀 포기의 둥근 덩이와 잎결
	tilt += (tf_n.xy * 2.0 - 1.0) * 1.1 * tuft_k;

	// 둑길과 바퀴 자국: 실제로 움푹 파인 노멀 기울기 + 다져진 흙의 매끈한 거칠기 대비
	float rut_k = 0.0;
	float rut_ice = 0.0;
	float rut_wet = 0.0;
	float rut_fill = 0.0;
	float rut_ra = 0.5;
	if (ruts > 0.5 && path > 0.01) {
		float rv = 0.55 * sin(u_ax * 0.16 + 0.7) + 0.25 * sin(u_ax * 0.37 + 2.0) - 0.55 * sin(0.7) - 0.25 * sin(2.0);
		float ru = road_u + 0.4 * sin(v_ax * 0.21 + 1.0);
		float da = v_ax - rv;
		float db = u_ax - ru;
		float path_w = smoothstep(0.35, 0.88, path);
		float track_d;
		vec2 cross_dir;
		if (abs(da) < 0.45) {
			track_d = abs(da) - 0.12;
			cross_dir = vec2(-view_sa, view_ca) * sign(da);
		} else {
			track_d = abs(db) - 0.11;
			cross_dir = vec2(view_ca, view_sa) * sign(db);
		}
		float rut = (1.0 - smoothstep(0.022, 0.068, abs(track_d))) * path_w;
		// 바퀴 자국 양쪽 가장자리의 파인 경사(실제 요철처럼 햇빛을 받음)
		float rut_slope = smoothstep(0.072, 0.028, abs(track_d)) * clamp(track_d * 24.0, -1.0, 1.0) * path_w;
		tilt += cross_dir * rut_slope * 0.26 * (1.0 - sn * 0.7);
		// 길 가장자리의 잔자갈·마른 흙 밝은 띠 + 바퀴 자국 안쪽은 짙고 촉촉하게 눌린 흙
		float shoulder = smoothstep(0.055, 0.11, abs(track_d)) * (1.0 - smoothstep(0.11, 0.19, abs(track_d))) * path_w;
		c = mix(c, rut_color * (0.86 + 0.24 * det_near.r), rut * 0.68);
		c *= 1.0 + shoulder * 0.06 * det_near.b;
		rut_k = rut;
#ifndef TEND_LITE
		// 촘촘한 질감(둘째 판): 길은 언 흙의 결을 짙게, 두 바퀴 자국 사이엔 마른 풀 한 줄, 자국에 고인 물은 군데군데 얼음
		if (rich_k > 0.001) {
			c = mix(c, c * pow(rs_a.rgb * 2.0, vec3(1.4)), rich_k * path_w * 0.6);
			float mid = (1.0 - smoothstep(-0.075, -0.045, track_d)) * path_w * rich_k;
			float mid_g = smoothstep(0.32, 0.62, det_near.a * 0.6 + det_fine.g * 0.4);
			c = mix(c, c * mix(vec3(0.8, 0.72, 0.6), vec3(1.25, 1.12, 0.82), det_fine.r), mid * mid_g * 0.75);
			// 고인 물(GD-46 고침): 자국 바닥부터 차오르는 얕은 웅덩이. 물높이(level)가 0.3~1m 마다 오르내려 웅덩이가 짧게 끊기고,
			// 3m 남짓한 무리(gate) 밖은 말라 있음. 자국 폭은 가운데가 가장 깊어(depth) 물이 적으면 가늘게, 많으면 넓게 참.
			// 물가 둘레는 물이 스며 젖은 흙(rut_wet)으로 이어짐
			float lv_n = vn(wpos.xz * 1.6 + 3.1) * 0.6 + vn(wpos.xz * 4.1 + 9.7) * 0.25 + det_near.r * 0.15;
			float gate = smoothstep(0.3, 0.55, vn(wpos.xz * 0.32 + 7.7));
			float level = (lv_n - 0.44) * 2.6 * gate;
			float depth = 1.0 - smoothstep(0.0, 0.075, abs(track_d));
			rut_fill = depth - 1.0 + level;
			float pk = path_w * rich_k * (1.0 - sn);
			rut_ice = smoothstep(0.0, 0.16, rut_fill) * pk;
			rut_wet = smoothstep(-0.12, 0.0, rut_fill) * (1.0 - smoothstep(0.0, 0.16, rut_fill)) * smoothstep(0.2, 0.6, gate) * pk;
		}
#endif
	}

	// 물가의 젖은 흙과 녹은 눈 가장자리: 짙고 채도 높은 젖은 진흙 + 낮은 거칠기로 햇빛 윤기
	float wv = wpos.y - water_level + (det_near.r - 0.5) * 0.055;
	float wet = 1.0 - smoothstep(-0.01, 0.24, wv);
	float soak = 1.0 - smoothstep(0.0, 0.065, wv);
	float damp = clamp(max(wet * 0.85, melt * 0.78), 0.0, 1.0);
	c = mix(c, c * wet_color * 1.45, wet * 0.78);
	c *= 1.0 - soak * 0.24 - melt * 0.22;
	// 촘촘한 질감(둘째 판): 눈 가장자리 바깥의 넓은 녹은 자리. 젖어 짙은 흙 위에 군데군데 다시 언 살얼음(금, 갇힌 기포, 서리 꽃)
	float ice_k = 0.0;
	float ice_rough = 0.1;
	vec2 ice_tilt = vec2(0.0);
#ifndef TEND_LITE
	// 위에서 멀리 보는 가꾸는 화면에서는 녹은 자리가 눈 둘레의 잿빛 띠로 보이므로 걷는 화면에서만
	float rich_melt = rich_far * (1.0 - tend_on);
	if (rich_melt > 0.001 && snow_soft > 0.0) {
		float melt_w = smoothstep(0.42, 0.49, sv_k) * (1.0 - sn);
		if (melt_w > 0.001) {
			vec4 ia = texture(rich_alb, vec3(wpos.xz / 1.6, 10.0));
			vec4 inr = texture(rich_nrm, vec3(wpos.xz / 1.6, 10.0));
			c *= 1.0 - melt_w * 0.22 * rich_melt;
			ice_k = smoothstep(0.6, 0.72, ia.r * 0.75 + det_near.g * 0.25) * melt_w * rich_melt;
			vec3 under = c * 0.45;
			vec3 ice_c = mix(under, vec3(0.45, 0.5, 0.58) * (0.55 + 0.45 * ia.r), 0.25);
			ice_c = mix(ice_c, vec3(0.88, 0.91, 0.95), ia.g * 0.5 + ia.b * 0.35);
			c = mix(c, ice_c, ice_k);
			ice_rough = ia.a;
			ice_tilt = (inr.xy * 2.0 - 1.0) * 0.5;
		}
	}
	if (rut_wet + rut_ice > 0.001) {
		// 둘레는 물이 스며 짙어진 흙
		c = mix(c, c * vec3(0.7, 0.66, 0.62), rut_wet * 0.75);
		// 웅덩이: 얇은 얼음 아래로 젖은 진흙이 비침(흙보다 밝지 않게). 물가 쪽 가장자리만 서리가 껴 조금 희고, 잔금은 옅게
		vec4 ra = texture(rich_alb, vec3(wpos.xz / 0.8, 10.0));
		rut_ra = ra.a;
		float lum_c = dot(c, vec3(0.2126, 0.7152, 0.0722));
		vec3 rice = mix(c * 0.5, vec3(lum_c) * vec3(0.52, 0.53, 0.56), 0.3);
		float rim = smoothstep(0.0, 0.04, rut_fill) * (1.0 - smoothstep(0.04, 0.13, rut_fill));
		rice = mix(rice, c * 1.0 + vec3(0.05), rim * 0.7);
		rice *= 1.0 + ra.g * 0.18;
		c = mix(c, rice, rut_ice);
	}
#endif

	// 눈 표면: 바람결 사스트루기 굴곡 + 고운 눈 알갱이 결, 가장자리 그림자·푸른빛 깊이, 결정 미세 반짝임
	vec2 snow_uv = vec2(wpos.x * 0.28 + wpos.z * 0.42, wpos.z * 0.16 - wpos.x * 0.12);
#ifdef TEND_LITE
	// 둘레는 눈결 무늬를 따로 읽지 않고, 이미 읽은 땅 무늬의 능선 결(G)로 바람에 쌓인 높낮이를 대신함(폰의 둘레 눈이 오려 붙인 흰 조각으로 보이지 않게)
	float sastrugi = clamp(det_far.g * 0.75 + det_near.g * 0.45 - 0.12, 0.0, 1.0);
#else
	float sastrugi = texture(ground_det, snow_uv).g;
#endif
	float snow_grain = (det_fine.r - 0.5) * 0.12 * detail_fade + (det_near.r - 0.5) * 0.08;
#ifdef TEND_LITE
	// 둘레의 눈은 요철 무늬를 한 번 읽어 빛이 눈더미에 걸리게 함(땅은 tilt 가 0 이고 눈에서만 snow_tilt 가 섞임)
	// 눈이 있는 구역(들녘)의 둘레만(TEND_LITE_SNOW, tend_ring_snow.gdshader). 숲과 냇가의 둘레 셰이더에는 이 몫이 아예 없음
#ifdef TEND_LITE_SNOW
	vec2 snow_nm = texture(ground_nm, snow_uv * 1.45).xy * 2.0 - 1.0;
#else
	vec2 snow_nm = vec2(0.0);
#endif
#else
	vec2 snow_nm = texture(ground_nm, snow_uv * 1.45).xy * 2.0 - 1.0;
#endif
	vec3 snow = snow_color * mix(vec3(0.84, 0.89, 0.96), vec3(1.04, 1.03, 1.01), sastrugi) * (1.0 + snow_grain);
#ifndef TEND_LITE
	// 눈 가장자리 안쪽: 녹다 다시 언 굵은 눈(흙 알갱이가 섞인 잿빛 싸락, 반들한 겉)
	float slush = rich_k * (1.0 - smoothstep(0.25, 0.8, sn)) * step(0.001, sn);
	snow = mix(snow, snow * mix(vec3(0.86, 0.84, 0.82), vec3(0.62, 0.56, 0.5), smoothstep(0.55, 0.8, det_fine.r)), slush * 0.85);
#endif
	// 눈더미 얇은 가장자리는 약간 푸르고 반투명하게, 경계선엔 얕은 굴곡음영
	snow = mix(snow * vec3(0.84, 0.89, 0.97), snow, smoothstep(0.0, 0.55, sn));
	c = mix(c, snow, sn);

	// 눈과 흙의 노멀 합성(눈이 쌓인 곳은 또렷한 바람결 노멀과 고운 눈결 요철)
	vec2 snow_tilt = snow_nm * 0.34 + nm_near * 0.12 * detail_fade + nm_fine * 0.14 * detail_fade;
#ifndef TEND_LITE
	// 눈 너울(바람에 다져진 덩이와 고운 알갱이)
	if (rich_k > 0.001 && sn > 0.01) {
		vec4 sw_n = texture(rich_nrm, vec3(wpos.xz / 2.2, 6.0));
		snow_tilt += (sw_n.xy * 2.0 - 1.0) * 0.5 * rich_k;
		c *= mix(1.0, mix(0.9, 1.04, sw_n.b), sn * rich_k);
	}
#endif
	tilt = mix(tilt, snow_tilt, sn);
	tilt = mix(tilt, ice_tilt, ice_k);
	// 웅덩이의 얼음은 판판함
	tilt *= 1.0 - rut_ice * 0.85;
#ifndef TEND_LITE
	// 눈 더미의 두께(둘째 판): 눈 값(sv_k)의 땅 위 기울기를 화면 미분으로 구해 가장자리를 비탈로 휘고, 해 반대쪽 발치에 그늘
	{
		vec2 dxw = dFdx(wpos.xz);
		vec2 dyw = dFdy(wpos.xz);
		float dxs = dFdx(sv_k);
		float dys = dFdy(sv_k);
		float det = dxw.x * dyw.y - dxw.y * dyw.x;
		vec2 g = abs(det) > 1e-9 ? vec2(dxs * dyw.y - dys * dxw.y, dxw.x * dys - dyw.x * dxs) / det : vec2(0.0);
		g = g / max(1.0, length(g) * 0.35);
		float bank = rich_far * step(0.001, sv_k) * tend_on;
		float slope_w = smoothstep(0.47, 0.53, sv_k) * (1.0 - smoothstep(0.56, 0.66, sv_k));
		tilt -= g * 0.55 * slope_w * bank;
		vec2 sxz = normalize(sun_dir.xz + vec2(1e-5));
		float toward = clamp(dot(normalize(g + vec2(1e-6)), sxz), 0.0, 1.0);
		float foot = smoothstep(0.38, 0.5, sv_k) * (1.0 - sn) * toward * (1.0 - smoothstep(0.2, 0.6, normalize(sun_dir).y));
		c *= 1.0 - foot * 0.3 * bank;
	}
#endif
	// 젖은 진흙은 수막 때문에 미세 요철이 살짝 매끈해짐
	tilt *= mix(1.0, 0.45, soak);
#ifdef TEND_LITE
#ifdef TEND_LITE_SNOW
	vec3 wnorm = normalize(vec3(n_base.x + tilt.x, n_base.y, n_base.z + tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);
#else
	vec3 wnorm = n_base;
#endif
#else
	vec3 wnorm = normalize(vec3(n_base.x + tilt.x, n_base.y, n_base.z + tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);
#endif

	// 물리 기반 거칠기와 정반사: 마른 흙(0.90), 다진 바퀴자국(0.76, 과한 은빛 반사 방지), 젖은 진흙(0.24~0.38), 눈(0.48~0.64)
	float soil_rough = mix(0.92, 0.82, det_near.r);
	soil_rough = mix(soil_rough, 0.76, rut_k * 0.85);
	soil_rough = mix(soil_rough, 0.24, soak);
	soil_rough = mix(soil_rough, 0.38, damp * (1.0 - soak));
	float snow_rough = mix(0.48, 0.64, sastrugi);
	float rough = mix(soil_rough, snow_rough, sn);
	float spec = mix(mix(0.24, 0.62, damp), 0.48, sn);
	rough = mix(rough, ice_rough, ice_k);
	spec = mix(spec, 0.62, ice_k);
	// 웅덩이는 은은하게 번들거리고(하늘을 거울처럼 되비치지 않게), 둘레의 젖은 흙은 조금 매끈
	rough = mix(rough, 0.55, rut_wet * 0.6);
	rough = mix(rough, 0.38 + rut_ra * 0.2, rut_ice);
	spec = mix(spec, 0.4, rut_ice);
	rough = mix(rough, 0.3, rs_wet);
	spec = mix(spec, 0.5, rs_wet);
	rough = mix(rough, 0.92, rf_moss);

	// 눈 표면 미세 결정 반짝임(스파클): 가까운 눈밭에서 낮은 겨울 햇빛이 결정에 반짝임
	vec3 sparkle_col = vec3(0.0);
#ifndef TEND_LITE
	if (sn > 0.2 && detail_fade > 0.05) {
		vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
		vec3 L = normalize(sun_dir);
		vec3 H = normalize(V + L);
		float n_dot_h = max(dot(wnorm, H), 0.0);
		float spark1 = texture(ground_det, wpos.xz * 2.8 + V.xz * 0.12).b;
		float spark2 = texture(ground_det, wpos.xz * 4.7 - V.xz * 0.09 + 0.37).b;
		float glint = smoothstep(0.84, 0.96, spark1 * spark2 * 1.45) * pow(n_dot_h, 3.0) * smoothstep(0.02, 0.25, L.y);
		sparkle_col = sun_color * glint * sun_energy * 1.35 * sn * detail_fade;
	}
#endif

	// 미세 틈새 차폐(AO): 흙 알갱이·눈턱 경계·고랑 골짜기에 자연스러운 접촉 깊이
	float micro_ao = mix(0.84, 1.0, det_near.r * 0.65 + 0.35);
	micro_ao *= 1.0 - snow_edge * 0.14;
	micro_ao *= mix(blade_ao, 1.0, sn);
	micro_ao *= mix(1.0, rs_n.a, rich_k * (1.0 - sn));
	micro_ao *= rs_gao;
	micro_ao *= rf_ao;

	// 가꾸는 화면: 구역의 테두리와 칸의 금, 구역 밖을 조금 가라앉힘, 판에서 멀어질수록 안개 빛(tend_land.gdshaderinc)
#ifdef TEND_LITE
	// 둘레 조각은 모두 구역 밖. 테두리에서 가라앉는 폭(out_ramp) 안쪽만 칸을 셈하고, 그 밖은 다 가라앉힌 빛
	if (length(wpos.xz) < 1.7320508 * hex_r * (zone_rings + 1.5) * unit + tl_out_ramp) {
		c = tend_land(c, wpos.xz, unit);
	} else {
		float lum_o = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = mix(c, vec3(lum_o), tl_out_desat * tend_on) * (1.0 - tl_out_dim * tend_on);
	}
#else
	c = tend_land(c, wpos.xz, unit);
#endif
	float f = fade_on * smoothstep(fade_r0, fade_r1, length(wpos.xz));
	float hz = tend_haze(wpos.xz);
	ALBEDO = c * (1.0 - f) * (1.0 - hz);
	EMISSION = (fade_color * f) * (1.0 - hz) + tl_haze_color * hz + sparkle_col * (1.0 - f) * (1.0 - hz);
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = mix(micro_ao, 1.0, max(f, hz));
#ifndef TEND_LITE
	// 눈에 은은한 푸른빛 산란(그늘진 눈이 딱딱한 회색이 아니라 맑은 겨울 눈처럼)
	BACKLIGHT = mix(vec3(0.0), vec3(0.14, 0.18, 0.26), sn * (1.0 - f) * (1.0 - hz));
#endif
}
