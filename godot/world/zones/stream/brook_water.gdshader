// 봄 냇가의 물. 웹 판 world3d.js(615df0a)의 brookWaterMat 을 옮김.
// - 속이 비침: 얕을수록 맑아 자갈 바닥이 보이고, 깊을수록 짙은 청록. 비스듬히 볼수록 하늘빛이 비침
// - 흐름: 물결이 흐르는 쪽으로 흐름(두 박자로 번갈아 섞는 흐름 지도). 얕고 빠른 여울에 흰 물살
// - 얕은 바닥에 어른거리는 빛
// 꼭짓점에 구운 값: UV = 흐르는 쪽(x, z), UV2 = (깊이(땅 단위), 빠르기 0~1). stream_water.gd 가 넣음
// 화면 뒤 그림과 깊이 그림을 읽지 않음. 그래서 Mobile 과 Compatibility 에서 같고 폰에서 가벼움
// 12월 7일 그래픽 올리기(GD-46): 하늘빛을 한 빛깔로 섞던 것을 반사 방향의 하늘빛과 해 반짝임으로 바꿈(다른 구역의 물과 같은 셈,
// world/water_common.gdshaderinc). 흐름과 흰 물살, 어른거리는 빛은 그대로. 물가는 깊이 0 쪽으로 더 부드럽게 스밈
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://world/water_common.gdshaderinc"

uniform sampler2D ripple : filter_linear_mipmap, repeat_enable;   // 시작할 때 코드로 만드는 64x64 잡음(RG 두 겹)
uniform vec3 shallow_color : source_color = vec3(0.435, 0.69, 0.635);
uniform vec3 deep_color : source_color = vec3(0.122, 0.353, 0.388);
uniform vec3 foam_color : source_color = vec3(0.957, 0.945, 0.918);
uniform vec3 sky_color : source_color = vec3(0.80, 0.86, 0.90);   // 예전 값(쓰지 않음. 하늘빛은 sky_top, sky_hor)
uniform float caustics = 1.0;     // 0 이면 어른거리는 빛을 끔(폰 낮음)
uniform float unit = 2.7;          // 땅 단위(m)
// 촘촘한 질감(GD-46 세 구역, 12월 20일): 재질 그림 묶음의 잔물결 층(12)을 흐르는 쪽으로 흘려 잔물결과 물살 거품을 더함. 폰 낮음은 끔
uniform float rich_on = 0.0;
uniform sampler2DArray rich_alb : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rich_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec4 brk;   // 깊이, 흐르는 쪽 x, z, 빠르기

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	brk = vec4(UV2.x, UV.x, UV.y, UV2.y);
}

void fragment() {
	vec2 p = wpos.xz / unit;
	vec2 fl = brk.yz;
	float sp = brk.w, dep = brk.x;
	float t = TIME * 0.22, p0 = fract(t), p1 = fract(t + 0.5), w = abs(1.0 - 2.0 * p0);
	vec2 q = p * 1.7, adv = fl * (0.25 + 1.6 * sp);
	vec2 a = texture(ripple, q - adv * p0).xy * 2.0 - 1.0;
	vec2 b = texture(ripple, q - adv * p1 + 0.43).xy * 2.0 - 1.0;
	vec2 c = texture(ripple, p * 0.55 + vec2(TIME * 0.006, TIME * 0.004)).xy * 2.0 - 1.0;
	vec2 n = mix(a, b, w) * (0.22 + 0.55 * sp) + c * 0.18;
	// 잔물결 한 겹을 더함(다른 구역의 물과 같은 무늬). 흐르는 쪽으로 같이 떠내려감
	float calm = water_far_calm(wpos, CAMERA_POSITION_WORLD);
	// 물결의 세기(GD-0 look-soft: 0.18, 0.6 에서. 물결 무늬가 그려진 듯 또렷했음)
	vec3 nw0 = water_normal(wpos.xz, 1.6, fl * (0.15 + 0.9 * sp), 0.13, TIME);
	vec3 nw = normalize(vec3((n.x * 0.45 + nw0.x) * calm, 1.0, (n.y * 0.45 + nw0.z) * calm));
	float r_foam = 0.0;
	if (rich_on > 0.5) {
		// 잔물결: 0.7m 한 장을 흐르는 쪽으로 두 박자 번갈아 흘림(위의 흐름 지도와 같은 박자). 2.3m 한 장은 천천히 바람결로.
		// 빠른 여울일수록 잔물결이 거칠고, 깊고 느린 소는 잔잔함. 멀리서는 밉맵이 고르게 함
		vec2 fm = fl * (0.25 + 1.6 * sp) * unit;
		vec2 wq = wpos.xz;
		vec4 r0 = texture(rich_nrm, vec3((wq - fm * p0) / 0.7, 12.0));
		vec4 r1 = texture(rich_nrm, vec3((wq - fm * p1) / 0.7 + 0.37, 12.0));
		vec4 r2 = texture(rich_nrm, vec3(vec2(wq.y, -wq.x) / 2.3 + vec2(TIME * 0.011, TIME * 0.007), 12.0));
		vec2 rn = mix(r0.xy, r1.xy, w) * 2.0 - 1.0;
		vec2 rn2 = r2.xy * 2.0 - 1.0;
		float rough_k = mix(0.35, 1.0, smoothstep(0.2, 0.8, sp)) * (1.0 - 0.5 * smoothstep(0.05, 0.25, dep));
		float near_k = 1.0 - smoothstep(6.0, 30.0, length(CAMERA_POSITION_WORLD - wpos));
		vec2 add = (rn * 0.55 * rough_k * (0.4 + 0.6 * near_k) + rn2 * 0.22) * calm;
		nw = normalize(vec3(nw.x * 0.8 + add.x, 1.0, nw.z * 0.8 + add.y));
		// 물살 거품: 얕고 빠른 여울에서 거품 줄과 방울이 흘러감
		float fa = mix(texture(rich_alb, vec3((wq - fm * p0) / 0.9, 12.0)).r, texture(rich_alb, vec3((wq - fm * p1) / 0.9 + 0.21, 12.0)).r, w);
		r_foam = smoothstep(0.5, 0.9, fa) * smoothstep(0.55, 0.95, sp) * (1.0 - smoothstep(0.03, 0.1, dep)) * 0.7;
	}
	NORMAL = world_to_view_normal(VIEW_MATRIX, nw);
	float k = 1.0 - exp(-dep * 6.5);
	float caust = 0.0;
	if (caustics > 0.5 && k < 0.95) {
		vec2 q4 = p * 4.0;
		float ca = vn(q4 + vec2(TIME * 0.35, TIME * 0.2)) + vn(q4 * 1.7 - vec2(TIME * 0.3, -TIME * 0.25));
		caust = pow(1.0 - abs(ca - 1.0), 6.0) * (1.0 - k);
	}
	vec2 side = vec2(-fl.y, fl.x);
	float fo = smoothstep(0.7, 0.95, vn(vec2(dot(p, fl) * 7.0 - TIME * 2.2 * sp, dot(p, side) * 30.0)))
		* smoothstep(0.45, 0.85, sp) * (1.0 - smoothstep(0.025, 0.075, dep));
	fo = max(fo * (1.0 - rich_on * 0.4), r_foam * 0.85);
	vec3 col = mix(mix(shallow_color, deep_color, k) + vec3(1.0, 0.97, 0.85) * caust * 0.35, foam_color, fo * 0.8);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float F = water_fresnel(nw, V, 0.04);
	vec3 r = reflect(-V, nw);
	// 하늘 비침 0.5(GD-0 look-soft: 0.7 에서. 물빛이 하늘빛으로 뜨지 않고 해 반짝임은 그대로)
	ALBEDO = col * (1.0 - F * 0.5 * (1.0 - fo));
	EMISSION = (water_sky(r) * F * 0.5 + water_glint(r, 1.0)) * (1.0 - fo);
	ALPHA = clamp((mix(0.2, 0.8, k) + F * 0.5 + fo * 0.5 + caust * 0.2) * smoothstep(0.0, 0.035, dep), 0.0, 0.97);
	ROUGHNESS = 0.2;
	SPECULAR = 0.4;
	// 가꾸는 화면: 판에서 멀어질수록 옅은 안개 빛으로(world/tend_land.gdshaderinc, 땅과 같은 셈)
	float hz = tend_haze(wpos.xz);
	ALBEDO *= 1.0 - hz;
	EMISSION = EMISSION * (1.0 - hz) + tl_haze_color * hz;
}
