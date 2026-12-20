// 들녘과 숲의 물(논물, 습지, 계곡, 연못)과 들녘의 겨울 얼음.
// - 물: 세 겹 잔물결, Beer-Lambert 깊이 흡수(얕은 바닥빛 -> 짙은 겨울 물빛), 하늘·구름 비침, 해 반짝임 길, 물가 잔거품
// - 얼음(ice > 0.5): 반투명한 겨울 논얼음. 매끈한 흑빙과 하얀 기포·서리 결이 뒤섞이고 미세 굴곡에 햇빛과 하늘이 비침
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://world/water_common.gdshaderinc"

uniform float ice = 0.0;
uniform vec3 deep_color : source_color = vec3(0.14, 0.25, 0.30);
uniform vec3 shallow_color : source_color = vec3(0.46, 0.45, 0.36);   // 얕은 곳: 바닥 흙빛이 비친 맑은 물
uniform vec3 ice_color : source_color = vec3(0.68, 0.74, 0.80);
uniform vec3 foam_color : source_color = vec3(0.95, 0.94, 0.91);
uniform float shallow_depth = 0.35;   // 미터. 이만큼 깊어지면 깊은 물빛
uniform float sky_mix = 1.0;          // 하늘 비침의 곱(구역이 줄일 수 있음)
uniform float wind = 1.0;             // 물결의 세기(구역이 줄일 수 있음)
uniform vec4 reflect_tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // 비친 하늘에 섞을 빛깔과 양(숲: 우거진 잎이 비침)
uniform float shore_ice = 0.0;        // 물가의 살얼음(들녘 1, GD-0). 0 이면 예전 그대로
// 촘촘한 질감(GD-0 rich 둘째 판): 물 댄 논의 얼음. ice_reach 는 살얼음 폭의 곱, ice_plates 는 가운데에 뜬 얼음판의 양.
// rich_ice 가 1 이면 재질 그림 묶음의 살얼음 층(10)에서 금, 기포, 서리 꽃을 읽음
uniform float ice_reach = 1.0;
uniform float ice_plates = 0.0;
uniform float rich_ice = 0.0;
uniform sampler2DArray rich_alb : filter_linear_mipmap_anisotropic, repeat_enable;
// rich_ripple 이 1 이면 재질 그림 묶음의 잔물결 층(12)을 가까운 물에 더함(여름 숲의 계곡과 못, GD-46 세 구역). 0 이면 예전 그대로
uniform float rich_ripple = 0.0;
uniform sampler2DArray rich_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying float depth_v;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	depth_v = UV.x;
}

void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float d = max(depth_v, 0.0);
	if (ice > 0.5) {
		// 겨울 논얼음: 어둡고 깊이 있는 흑빙 위에 하얀 서리 결·가장자리 눈테·햇빛 반짝임
		float n_macro = vn(wpos.xz * 0.55) * 0.62 + vn(wpos.xz * 1.85 + 5.1) * 0.38;
		float n_streak = vn(vec2(wpos.x * 2.6 + wpos.z * 1.2, wpos.z * 0.9 - wpos.x * 0.6));
		float frost_patch = smoothstep(0.48, 0.78, n_macro * 0.72 + n_streak * 0.28);
		float shore_frost = 1.0 - smoothstep(0.008, 0.11, d);
		float frost = clamp(frost_patch * 0.72 + shore_frost * 0.85, 0.0, 1.0);
		vec2 tilt = wave_tilt(wpos.xz * 0.52) * 0.08 + wave_tilt(wpos.xz * 2.1 + 0.31) * 0.045;
		vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
		NORMAL = world_to_view_normal(VIEW_MATRIX, n);
		// 깊은 곳은 짙은 물밑 흙빛이 비치는 흑빙, 서리 낀 곳은 차분한 겨울 유백빛
		vec3 black_ice = mix(shallow_color * 0.42, deep_color * 0.55, smoothstep(0.0, 0.16, d));
		vec3 base = mix(black_ice, ice_color * vec3(0.96, 0.98, 1.02), frost * 0.78 + 0.12);
		float F = water_fresnel(n, V, 0.05) * mix(0.88, 0.22, frost);
		vec3 r = reflect(-V, n);
		ALBEDO = base * (1.0 - F * 0.65);
		EMISSION = water_sky(r) * F * 0.78 + water_glint(r, mix(0.85, 0.12, frost)) * mix(1.1, 0.18, frost);
		ROUGHNESS = mix(0.10, 0.66, frost);
		SPECULAR = mix(0.82, 0.24, frost);
		ALPHA = clamp(mix(0.76, 0.97, smoothstep(0.0, 0.07, d) + frost * 0.22), 0.0, 0.98) * smoothstep(-0.008, 0.022, depth_v);
	} else {
		float t = TIME;
		// 잔물결: 바람에 천천히 흐르는 3겹 파문, 얕은 물가에서는 잔잔하게
		float calm = smoothstep(0.0, 0.12, d);
		vec3 n = water_normal(wpos.xz, 2.5, vec2(0.13, 0.055), 0.34 * wind * (0.32 + 0.68 * calm) * water_far_calm(wpos, CAMERA_POSITION_WORLD), t);
		if (rich_ripple > 0.5) {
			// 잔물결 두 겹이 바람 따라 천천히 엇갈려 흐름. 가까운 물(6~30m)만, 물가는 잔잔하게
			float near_k = 1.0 - smoothstep(6.0, 30.0, length(CAMERA_POSITION_WORLD - wpos));
			if (near_k > 0.001) {
				vec4 r1 = texture(rich_nrm, vec3(wpos.xz / 0.8 + vec2(0.045, 0.018) * t, 12.0));
				vec4 r2 = texture(rich_nrm, vec3(wpos.xz / 2.2 - vec2(0.012, 0.03) * t, 12.0));
				vec2 add = ((r1.xy * 2.0 - 1.0) * 0.32 + (r2.xy * 2.0 - 1.0) * 0.2) * wind * (0.3 + 0.7 * calm) * near_k;
				n = normalize(n + vec3(add.x, 0.0, add.y));
			}
		}
		NORMAL = world_to_view_normal(VIEW_MATRIX, n);
		// Beer-Lambert 깊이 흡수: 얕은 곳은 투명하고 따뜻, 깊을수록 차갑고 짙은 물빛
		float absorb = 1.0 - exp(-d * (3.2 / max(shallow_depth, 0.05)));
		vec3 body = mix(shallow_color, deep_color, clamp(absorb, 0.0, 1.0));
		float F = water_fresnel(n, V, 0.03);
		vec3 r = reflect(-V, n);
		// 물가 잔물살과 미세 거품
		float lap = 0.0;
		if (water_detail > 0.5) {
			float ph = vn(wpos.xz * 1.4) * 6.2831;
			float wave_ring = sin(t * 1.15 + ph - d * 18.0);
			lap = smoothstep(0.032, 0.0, abs(d - 0.022 - 0.014 * wave_ring)) * (1.0 - smoothstep(0.025, 0.075, d));
			lap += smoothstep(0.018, 0.0, d) * 0.35 * (0.6 + 0.4 * vn(wpos.xz * 6.0 + t * 0.2));
		}
		lap = clamp(lap, 0.0, 1.0);
		ALBEDO = mix(body * (1.0 - F * sky_mix * 0.85), foam_color, lap * 0.6);
		vec3 sky = mix(water_sky(r), reflect_tint.rgb, reflect_tint.a * (1.0 - smoothstep(0.22, 0.88, r.y)));
		EMISSION = (sky * F * sky_mix + water_glint(r, 1.0)) * (1.0 - lap * 0.55);
		ROUGHNESS = mix(0.07, 0.55, lap);
		SPECULAR = mix(0.75, 0.2, lap);
		ALPHA = clamp(mix(0.45, 0.96, absorb) + F * 0.48, 0.0, 0.98) * smoothstep(-0.005, 0.032, depth_v);
		if (shore_ice > 0.0) {
			// 물가의 살얼음: 얕은 곳부터 굽이진 띠로 얼고, 끝은 얇아 비침. 금 간 하얀 결과 기포
			float n1 = vn(wpos.xz * 1.6 + 3.7);
			float n2 = vn(wpos.xz * 5.2 + 1.1);
			float reach = (0.05 + 0.26 * n1 + 0.06 * n2) * ice_reach;
			float ik = (1.0 - smoothstep(reach * 0.55, reach, d)) * shore_ice;
			// 가운데에 뜬 얼음판(굽이진 가장자리)
			if (ice_plates > 0.0) {
				float pl = vn(wpos.xz * 0.75 + 11.3) * 0.7 + n2 * 0.3;
				ik = max(ik, smoothstep(0.6 - ice_plates * 0.25, 0.64 - ice_plates * 0.25, pl) * shore_ice);
			}
			ik = min(ik, 1.0);
			float crack = (1.0 - smoothstep(0.0, 0.025, abs(vn(wpos.xz * 3.1) - 0.5))) * 0.3;
			vec3 ice_c = mix(ice_color * vec3(0.82, 0.86, 0.92), vec3(0.92, 0.94, 0.97), smoothstep(0.35, 0.85, n2 * 0.6 + n1 * 0.4) * 0.8);
			if (rich_ice > 0.5) {
				vec4 ia = texture(rich_alb, vec3(wpos.xz / 1.6, 10.0));
				// 얇은 곳은 짙은 물이 비치는 검은 얼음, 두꺼운 곳과 기포는 희게. 금은 희고 가늘게
				ice_c = mix(ice_color * vec3(0.55, 0.62, 0.7), ice_c, smoothstep(0.25, 0.75, ia.r));
				ice_c = mix(ice_c, vec3(0.93, 0.95, 0.98), ia.g * 0.8 + ia.b * 0.6);
				crack = 0.0;
			}
			ice_c *= 1.0 - crack;
			float edge_thin = smoothstep(reach * 0.55, reach * 0.9, d);
			ALBEDO = mix(ALBEDO, ice_c, ik * (0.9 - edge_thin * 0.45));
			EMISSION *= 1.0 - ik * 0.7;
			ROUGHNESS = mix(ROUGHNESS, 0.32, ik);
			SPECULAR = mix(SPECULAR, 0.5, ik);
			ALPHA = max(ALPHA, ik * mix(0.95, 0.6, edge_thin) * smoothstep(-0.005, 0.02, depth_v));
		}
	}
	// 가꾸는 화면: 판에서 멀어질수록 옅은 안개 빛으로(world/tend_land.gdshaderinc, 땅과 같은 셈)
	float hz = tend_haze(wpos.xz);
	ALBEDO *= 1.0 - hz;
	EMISSION = EMISSION * (1.0 - hz) + tl_haze_color * hz;
}
