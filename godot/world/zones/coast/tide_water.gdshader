// 바닷가의 오르내리는 물. 납작한 면 하나가 물높이에 있고, 땅이 더 높은 곳은 깊이 검사가 가려 줌.
// UV.x 는 그 꼭짓점 아래 땅의 높이(미터). 깊이 = 면의 높이 - 땅의 높이. 얕을수록 옅고 따뜻한 빛, 깊을수록 물빛.
// 거울 반사와 물결 무늬 없음(그림 방향). 비스듬히 볼수록 하늘빛. 물가의 띠는 부드러운 폭만.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.30, 0.54, 0.62);     // 물 6C97A2 둘레보다 조금 짙고 푸르게(안개 속에서도 바다로 읽히게)
uniform vec3 shallow_color : source_color = vec3(0.42, 0.66, 0.70);  // 얕은 곳: 옅은 청록(밀물에 잠긴 갯벌이 물로 읽히게)
uniform vec3 sky_color : source_color = vec3(0.80, 0.84, 0.90);
uniform vec3 foam_color : source_color = vec3(0.95, 0.91, 0.84);
uniform float sky_mix = 0.30;
uniform float shallow_depth = 0.28;   // 미터. 이보다 얕으면 모래 빛이 섞임
uniform float edge_width = 0.04;      // 물가 띠의 폭(미터)

varying float ground;
varying vec3 wpos;

void vertex() {
	ground = UV.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float depth = max(wpos.y - ground, 0.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 c = mix(shallow_color, deep_color, smoothstep(0.0, shallow_depth, depth));
	c = mix(c, sky_color, clamp(fres * sky_mix, 0.0, 0.5));
	float edge = 1.0 - smoothstep(0.0, edge_width, depth);
	c = mix(c, foam_color, edge * 0.7);
	ALBEDO = c;
	EMISSION = c * 0.2;   // 물은 낮은 해에도 칙칙하지 않게 조금 스스로 밝음
	ALPHA = mix(0.72, 0.96, smoothstep(0.0, 0.2, depth));
	ROUGHNESS = 0.4;
	SPECULAR = 0.3;
}
