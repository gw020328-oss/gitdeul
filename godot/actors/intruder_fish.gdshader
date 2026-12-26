// 냇가의 불청객 물고기(배스, 블루길)의 몸. actor_intruder_fish.gd 가 씀. 토종 물고기는 모형의 재질 그대로
// - 물보다 나중에 그려(render_priority) 물빛 막에 덮이지 않음. 대신 물낯 아래로 잠긴 만큼 여기서 물빛을 섞음
// - 무늬는 모형 자리(뼈대가 움직인 뒤의 VERTEX)로 그림: t 는 주둥이 0 ~ 꼬리자루 1, h 는 배 -1 ~ 등 1. 그림 파일을 읽지 않음
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform float bluegill = 0.0;      // 0 배스, 1 블루길
uniform vec2 ends = vec2(0.17, -0.17);   // 주둥이와 꼬리자루의 z(모형 자리)
uniform vec2 girth = vec2(0.067, 0.05);  // 몸 가운데의 높이, 몸 높이의 반
uniform vec3 tint : source_color = vec3(0.3, 0.5, 0.5);
uniform float amount = 0.0;        // 잠긴 데에 섞는 물빛의 양
uniform float water_y = 0.0;

varying vec3 body;
varying float wet;

float spot(vec2 p, vec2 at, vec2 r) {
	return 1.0 - smoothstep(0.75, 1.1, length((p - at) / r));
}

void vertex() {
	body = VERTEX;
	wet = water_y - (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float t = (ends.x - body.z) / (ends.x - ends.y);
	float h = (body.y - girth.x) / girth.y;
	vec2 p = vec2(t, h);
	float fin = max(smoothstep(1.0, 1.1, h), smoothstep(1.0, 1.05, t));
	vec3 col;
	if (bluegill < 0.5) {
		// 배스: 밝은 올리브 등, 옆줄의 검은 띠(들쭉날쭉), 흰 배, 눈 뒤까지 찢어진 큰 입
		col = mix(vec3(0.56, 0.54, 0.38), vec3(0.24, 0.28, 0.07), smoothstep(-0.5, 0.1, h));
		col = mix(col, vec3(0.13, 0.17, 0.035), smoothstep(0.55, 0.9, h));
		float edge = 0.2 + 0.07 * sin(t * 44.0) + 0.04 * sin(t * 97.0);
		float band = (1.0 - smoothstep(edge - 0.05, edge + 0.05, abs(h - 0.18))) * smoothstep(0.24, 0.3, t);
		col = mix(col, vec3(0.012, 0.018, 0.01), band);
		col = mix(col, vec3(0.11, 0.14, 0.035), fin);
		float gape = (1.0 - smoothstep(0.05, 0.1, abs(h + 0.05 + t * 1.6))) * (1.0 - smoothstep(0.17, 0.2, t));
		col = mix(col, vec3(0.02, 0.015, 0.01), gape);
		col = mix(col, vec3(0.01), spot(p, vec2(0.12, 0.3), vec2(0.028, 0.17)));
	} else {
		// 블루길: 짙은 등에 세로 줄, 주황 가슴과 배, 푸른 뺨, 아가미 뒤의 검은 점(옅은 테)
		col = mix(vec3(0.72, 0.24, 0.02), vec3(0.19, 0.24, 0.08), smoothstep(-0.25, 0.1, h));
		float bars = smoothstep(0.1, 0.5, sin(t * 38.0)) * smoothstep(-0.1, 0.2, h) * smoothstep(0.3, 0.36, t);
		col = mix(col, vec3(0.035, 0.06, 0.03), bars * 0.85);
		col = mix(col, vec3(0.09, 0.2, 0.22), (1.0 - smoothstep(0.16, 0.24, t)) * smoothstep(-0.6, -0.1, h));
		col = mix(col, vec3(0.08, 0.12, 0.04), fin);
		col = mix(col, vec3(0.5, 0.46, 0.24), spot(p, vec2(0.29, 0.3), vec2(0.09, 0.42)));
		col = mix(col, vec3(0.005, 0.007, 0.012), spot(p, vec2(0.28, 0.3), vec2(0.065, 0.31)));
		col = mix(col, vec3(0.01), spot(p, vec2(0.1, 0.25), vec2(0.03, 0.15)));
	}
	ALBEDO = mix(col, tint, amount * smoothstep(-0.01, 0.12, wet));
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	ALPHA = 1.0;   // 비치는 것들의 차례에 넣어 물 다음에 그림
}
