// 들녘과 숲의 물(논물, 습지, 계곡, 연못)과 들녘의 얼음. 12월 7일 그래픽 올리기(GD-46)로 고침.
// 예전: 무광에 가까운 움직이지 않는 면(설계 7장의 "거울 반사는 하지 않음"). 규원이 바란 것은 실제처럼 살아 있는 물이라 바꿈.
// - 잔물결이 바람에 천천히 흐름. 비스듬히 볼수록 하늘빛이 비치고, 낮은 해가 물 위에 반짝이는 길을 냄(water_common)
// - 얕은 곳은 바닥 빛이 비쳐 따뜻하고 옅게, 깊은 곳은 짙은 물빛. 물가는 깊이 0 쪽으로 옅어져 땅에 부드럽게 스밈
// 꼭짓점에 구운 값: UV.x = 그 자리의 깊이(미터, 물 높이 - 땅 높이. 물 밖의 꼭짓점은 음수). terrain.gd 의 _water_mesh 가 넣음
// ice 가 1 이면 얼어붙은 무논과 물길: 옅고 따뜻한 회청빛, 물결 없이 넓은 얼룩과 옅은 윤기만.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://world/water_common.gdshaderinc"

uniform float ice = 0.0;
uniform vec3 deep_color : source_color = vec3(0.24, 0.40, 0.45);
uniform vec3 shallow_color : source_color = vec3(0.52, 0.56, 0.48);   // 얕은 곳: 바닥 흙빛이 비친 물
uniform vec3 ice_color : source_color = vec3(0.78, 0.80, 0.84);
uniform vec3 foam_color : source_color = vec3(0.96, 0.94, 0.90);
uniform float shallow_depth = 0.35;   // 미터. 이만큼 깊어지면 깊은 물빛
uniform float sky_mix = 1.0;          // 하늘 비침의 곱(구역이 줄일 수 있음)
uniform float wind = 1.0;             // 물결의 세기(구역이 줄일 수 있음)
uniform vec4 reflect_tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // 비친 하늘에 섞을 빛깔과 양(숲: 우거진 잎이 비침)

varying vec3 wpos;
varying float depth_v;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	depth_v = UV.x;
}

void fragment() {
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	float d = max(depth_v, 0.0);
	if (ice > 0.5) {
		// 얼음: 넓은 얼룩만(금 간 무늬 없이), 낮게 보면 하늘빛이 조금, 해 쪽으로 흐린 윤기
		vec3 base = ice_color * (0.94 + 0.12 * vn(wpos.xz / 3.0));
		vec3 n = vec3(0.0, 1.0, 0.0);
		float F = water_fresnel(n, V, 0.04) * 0.45;
		vec3 r = reflect(-V, n);
		ALBEDO = base * (1.0 - F);
		EMISSION = water_sky(r) * F + water_glint(r, 0.04) * 0.25;
		ROUGHNESS = 0.6;
		SPECULAR = 0.2;
		ALPHA = smoothstep(-0.01, 0.02, depth_v);
	} else {
		float t = TIME;
		// 잔물결: 2.2m 무늬가 바람에 천천히(0.12m/초) 흐름. 얕은 물가에서는 잔잔하게
		float calm = smoothstep(0.0, 0.12, d);
		vec3 n = water_normal(wpos.xz, 2.6, vec2(0.12, 0.05), 0.3 * wind * (0.35 + 0.65 * calm) * water_far_calm(wpos, CAMERA_POSITION_WORLD), t);
		NORMAL = world_to_view_normal(VIEW_MATRIX, n);
		float k = smoothstep(0.0, shallow_depth, d);
		vec3 body = mix(shallow_color, deep_color, k);
		float F = water_fresnel(n, V, 0.06);
		vec3 r = reflect(-V, n);
		// 물가: 깊이 0 쪽으로 옅어지고, 아주 얕은 곳에 흰 물살이 느리게 밀려왔다 물러남
		float lap = 0.0;
		if (water_detail > 0.5) {
			float ph = vn(wpos.xz * 1.3) * 6.2831;
			lap = smoothstep(0.035, 0.0, abs(d - 0.025 - 0.015 * sin(t * 0.9 + ph))) * (1.0 - smoothstep(0.03, 0.07, d));
		}
		ALBEDO = mix(body * (1.0 - F * sky_mix), foam_color, lap * 0.55);
		vec3 sky = mix(water_sky(r), reflect_tint.rgb, reflect_tint.a * (1.0 - smoothstep(0.25, 0.9, r.y)));
		EMISSION = (sky * F * sky_mix + water_glint(r, 1.0)) * (1.0 - lap * 0.5);
		ROUGHNESS = 0.25;
		SPECULAR = 0.3;
		ALPHA = clamp(mix(0.55, 0.94, k) + F * 0.4, 0.0, 0.97) * smoothstep(-0.005, 0.035, depth_v);
	}
}
