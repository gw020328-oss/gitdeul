// 바닷가의 오르내리는 물. 납작한 면 하나가 물높이에 있고, 땅이 더 높은 곳은 깊이 검사가 가려 줌.
// UV.x 는 그 꼭짓점 아래 땅의 높이(미터). 깊이 = 면의 높이 - 땅의 높이. 얕을수록 옅고 따뜻한 빛, 깊을수록 물빛.
// 12월 7일 그래픽 올리기(GD-46): 예전에는 거울 반사와 물결 무늬가 없는 납작한 면이었음. 이제
// - 먼바다에서 뭍 쪽(+x)으로 밀려오는 너울(큰 무늬)과 잔물결(작은 무늬)이 겹쳐 움직임
// - 비스듬히 볼수록 하늘빛이 비치고 낮은 해가 물 위에 반짝이는 길을 냄(world/water_common.gdshaderinc)
// - 얕은 곳으로 밀려드는 흰 물결선 몇 줄이 뭍에 닿으며 사라지고, 물가에는 부드러운 거품 띠
// 면은 그대로 납작함(물높이 규칙과 물때 셈은 바꾸지 않음). 너울은 노멀과 빛깔로만 그림.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://world/water_common.gdshaderinc"

uniform vec3 deep_color : source_color = vec3(0.30, 0.54, 0.62);     // 물 6C97A2 둘레보다 조금 짙고 푸르게(안개 속에서도 바다로 읽히게)
uniform vec3 shallow_color : source_color = vec3(0.48, 0.59, 0.56);  // 얕은 곳: 탁한 갯물(GD-0 look-soft. 옅은 청록 0.46, 0.66, 0.66 에서)
uniform vec3 sky_color : source_color = vec3(0.80, 0.84, 0.90);      // 예전 값(쓰지 않음. 하늘빛은 sky_top, sky_hor)
uniform vec3 foam_color : source_color = vec3(0.97, 0.95, 0.90);
// 너울과 잔물결의 세기, 하늘 비침의 몫. GD-0 look-soft: 갯물이 밝은 하늘빛에 무늬가 그려진 꼴이라 1 과 1 에서 줄임
uniform float wave_amt = 0.7;
uniform float sky_mix = 0.6;
uniform float shallow_depth = 0.32;   // 미터. 이보다 얕으면 모래 빛이 섞임
uniform float edge_width = 0.05;      // 물가 거품 띠의 폭(미터)
uniform vec2 shore_dir = vec2(1.0, 0.0);   // 물결이 밀려가는 쪽(뭍 쪽, 월드 xz)
uniform float cut_on = 0.0;      // 1 이면 판 밖을 잘라 냄(가꾸는 화면의 흙 덩어리, 그래픽 올리기 7)
uniform float cut_rings = 4.0;
uniform float cut_unit = 2.7;
// 가꾸는 화면(GD-0): 물에 잠긴 칸의 금과 구역의 테두리는 땅이 아니라 물 면에 그음(땅 셰이더는 잠긴 곳의 금을 지움).
// 값(zone_rings, hex_r, tl_*)은 바닷가 zone.gd 가 땅 재질의 것을 옮겨 넣음. tend_lines 가 0 이면 예전처럼 금이 없음
uniform float tend_lines = 0.0;
// 촘촘한 질감(GD-46 세 구역, 12월 20일): 재질 그림 묶음의 잔물결 층(12)을 뭍 쪽으로 흘려 잔물결을 더함. 폰 낮음은 끔
uniform float rich_on = 0.0;
uniform sampler2DArray rich_alb : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rich_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tend_clear = 0.55;  // 가꾸는 화면에서 구역 안의 물이 맑아지는 정도(곱하는 불투명도). 잠긴 칸의 바닥이 읽히게
#include "res://world/board_cut.gdshaderinc"

varying float ground;
varying vec3 wpos;

void vertex() {
	ground = UV.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cut_on > 0.5 && !board_cut_inside(wpos.xz, cut_unit, cut_rings)) {
		discard;
	}
	float t = TIME;
	float depth = max(wpos.y - ground, 0.0);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	vec2 sd = normalize(shore_dir);
	// 너울: 7m 무늬가 뭍 쪽으로 0.6m/초. 잔물결: 2m 무늬가 비스듬히. 얕은 곳은 너울이 눌려 잔잔함
	float open_sea = smoothstep(0.02, 0.5, depth);
	float calm = water_far_calm(wpos, CAMERA_POSITION_WORLD);
	vec3 n1 = water_normal(wpos.xz, 7.0, sd * 0.6, 0.5 * wave_amt * open_sea * (0.5 + 0.5 * calm), t);
	vec3 n2 = water_normal(wpos.xz + 13.0, 1.9, vec2(sd.y, -sd.x) * 0.15 + sd * 0.1, 0.28 * wave_amt * calm, t);
	vec3 n = normalize(vec3(n1.x + n2.x, 1.0, n1.z + n2.z));
	if (rich_on > 0.5) {
		// 잔물결: 0.8m 한 장을 뭍 쪽으로 천천히, 2.6m 한 장을 비스듬히. 가까울수록 또렷하고, 아주 얕은 물가는 잔잔함
		float near_k = 1.0 - smoothstep(8.0, 40.0, length(CAMERA_POSITION_WORLD - wpos));
		vec2 q0 = wpos.xz / 0.8 - sd * t * 0.09;
		vec2 q1 = vec2(wpos.z, -wpos.x) / 2.6 + vec2(t * 0.012, t * 0.008);
		vec2 r0 = texture(rich_nrm, vec3(q0, 12.0)).xy * 2.0 - 1.0;
		vec2 r1 = texture(rich_nrm, vec3(q1, 12.0)).xy * 2.0 - 1.0;
		vec2 add = (r0 * 0.38 * (0.35 + 0.65 * near_k) + r1 * 0.2) * calm * smoothstep(0.0, 0.08, depth) * wave_amt;
		n = normalize(vec3(n.x + add.x, 1.0, n.z + add.y));
	}
	NORMAL = world_to_view_normal(VIEW_MATRIX, n);
	float k = smoothstep(0.0, shallow_depth, depth);
	vec3 body = mix(shallow_color, deep_color, k);
	// 너울 마루는 조금 밝고 골은 조금 짙게(빛이 비껴드는 바다처럼)
	body *= 0.92 + 0.16 * clamp(dot(n1.xz, -sd) * 2.0 + 0.5, 0.0, 1.0);
	float F = water_fresnel(n, V, 0.05);
	vec3 r = reflect(-V, n);
	// 밀려드는 물결선: 깊이를 따라 줄이 서고, 때가 흐르면 얕은 쪽(뭍)으로 옮겨 가 물가에서 사라짐
	float foam = 0.0;
	if (water_detail > 0.5) {
		float wob = (texture(wave_nm, wpos.xz / 9.0 + vec2(t * 0.01, 0.0)).x - 0.5) * 0.08;
		float band = fract(depth * 5.5 + wob - t * 0.12);
		float line = smoothstep(0.0, 0.05, band) * (1.0 - smoothstep(0.05, 0.2, band));
		float broken = smoothstep(0.35, 0.65, texture(wave_nm, wpos.xz / 3.0 - sd * t * 0.08).y);
		foam = line * broken * (1.0 - smoothstep(0.05, 0.3, depth)) * smoothstep(0.0, 0.03, depth);
	}
	float edge = 1.0 - smoothstep(0.0, edge_width, depth);
	foam = max(foam * 0.85, edge * 0.75);
	ALBEDO = mix(body * (1.0 - F * sky_mix), foam_color, foam);
	EMISSION = (water_sky(r) * F * sky_mix + water_glint(r, 1.0)) * (1.0 - foam) + body * 0.08;
	ALPHA = clamp(mix(0.70, 0.96, smoothstep(0.0, 0.2, depth)) + F * 0.3, 0.0, 0.98) * smoothstep(0.0, 0.012, depth);
	ROUGHNESS = 0.3;
	SPECULAR = 0.3;
	if (tend_on > 0.5 && tend_lines > 0.5) {
		vec2 tl_info;
		ALBEDO = tend_land_k(ALBEDO, wpos.xz, cut_unit, 1.0, tl_info);
		ALPHA = mix(ALPHA * mix(1.0, tend_clear, tl_info.y), 0.92, tl_info.x * smoothstep(0.0, 0.004, depth));
		EMISSION *= 1.0 - tl_info.x;
	}
	// 가꾸는 화면: 판에서 멀어질수록 옅은 안개 빛으로(world/tend_land.gdshaderinc, 땅과 같은 셈)
	float hz = tend_haze(wpos.xz);
	ALBEDO *= 1.0 - hz;
	EMISSION = EMISSION * (1.0 - hz) + tl_haze_color * hz;
}
