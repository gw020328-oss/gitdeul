// 불청객 물고기가 물낯에 내는 물살. actor_intruder_fish.gd 가 씀. 물고기마다 네모 한 장, 그림 파일 없음
// 퍼지는 동그란 잔물결 + 꼬리 뒤로 벌어지는 두 줄. 빛깔은 냇물의 흰 물살과 같고 햇빛을 받아 밤에는 어두워짐
// UV 의 v 는 앞(머리 쪽) 0 ~ 뒤 1. 몸은 v 0.35 에 있음
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

uniform vec3 foam_color : source_color = vec3(0.957, 0.945, 0.918);
uniform float go = 0.0;      // 헤엄치는 정도 0~1. 0 이면 잔물결만
uniform float beat = 0.0;    // 물고기의 시계(초)

varying float far;   // 멀리서(3인칭으로 걷는 화면) 줄이 화소보다 가늘어져 사라지지 않게 굵고 짙게

void vertex() {
	far = smoothstep(4.0, 12.0, distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz));
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.35)) * 2.0;   // 네모의 반이 1
	float r = length(p);
	float ang = atan(p.x, p.y);
	float wob = 0.008 * sin(ang * 3.0 + beat * 1.3) + 0.005 * sin(ang * 7.0 - beat * 2.1);
	float torn = 0.55 + 0.45 * sin(ang * 4.0 + beat * 0.9 + sin(ang * 9.0) * 1.3);   // 고리가 군데군데 끊겨 물결로 읽히게
	float rings = 0.0;
	for (int i = 0; i < 2; i++) {
		float k = fract(beat * 0.45 + float(i) * 0.5);
		rings += (1.0 - smoothstep(0.003 + 0.012 * far, 0.026 + 0.026 * far, abs(r + wob - 0.12 - 0.5 * k))) * (1.0 - k) * smoothstep(0.0, 0.12, k);
	}
	// 꼬리 물살: 뒤로 갈수록 벌어지고 옅어짐
	float back = p.y;
	float arm = abs(abs(p.x + 0.012 * sin(back * 16.0 - beat * 6.0)) - 0.02 - back * 0.27);
	float vee = (1.0 - smoothstep(0.004 + 0.012 * far, 0.022 + 0.025 * far + 0.03 * max(back, 0.0), arm)) * smoothstep(0.1, 0.25, back) * (1.0 - smoothstep(0.3, 0.95, back)) * (0.7 + 0.3 * sin(back * 40.0 - beat * 9.0));
	ALBEDO = foam_color;
	ROUGHNESS = 1.0;
	ALPHA = clamp((rings * mix(torn, 1.0, far * 0.6) * mix(0.5, 0.35, go) + vee * 0.5 * go) * (1.0 + 0.5 * far), 0.0, 0.55 + 0.15 * far);
}
