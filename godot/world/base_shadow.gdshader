// 흙 덩어리 밑의 바닥 그늘(그래픽 올리기 7). 덩어리 둘레에 부드럽게 번지는 그늘 하나. 빛을 받지 않아 어느 렌더러에서나 같음
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 shade : source_color = vec4(0.353, 0.275, 0.204, 0.42);
uniform float r0 = 12.0;     // 덩어리의 반지름(미터)
uniform float soft = 0.32;   // 번지는 폭(반지름의 몫)

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = length(wpos.xz - NODE_POSITION_WORLD.xz) / r0;
	float k = 1.0 - smoothstep(0.82, 1.0 + soft, d);
	ALBEDO = shade.rgb;
	ALPHA = shade.a * k * k;
}
