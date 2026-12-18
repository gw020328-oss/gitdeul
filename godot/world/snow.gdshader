// 들녘의 눈발(12월 7일 그래픽 올리기, GD-46). 웹 판 world3d.js 의 buildSnow, snowFrame 을 옮김.
// 눈송이 자리를 셰이더가 셈: 송이마다의 씨앗(0~1, MultiMesh 의 자리에 넣어 둠)과 시간으로 카메라 둘레 상자 안을 떨어지고,
// 상자를 벗어나면 반대쪽에서 다시 나옴. 스크립트가 장면마다 자리를 고치지 않아 CPU 를 쓰지 않음. 송이는 카메라를 보는 작은 판
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

uniform vec3 box = vec3(16.0, 9.0, 16.0);   // 카메라 둘레 상자(m)
uniform float size = 0.028;                 // 송이 크기(m): 화면을 가리지 않고 섬세하게
uniform float amount = 0.72;
uniform vec3 tint : source_color = vec3(1.0);

varying float fade;

vec3 wrap(vec3 v, vec3 b) {
	return mod(v, b) - b * 0.5;
}

void vertex() {
	vec3 s = MODEL_MATRIX[3].xyz;   // 씨앗
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float t = TIME;
	// 웹 판과 같은 움직임(웹 단위 x 2.7m): 옆으로 천천히 흐르며, 송이마다 조금씩 다른 빠르기로 떨어지고 살랑임
	vec3 v = vec3(
		s.x * box.x + t * 0.32 + sin(t * 0.6 + s.y * 20.0) * 0.22,
		s.y * box.y - t * (0.6 + s.x * 0.32),
		s.z * box.z + cos(t * 0.5 + s.x * 20.0) * 0.22);
	vec3 p = cam + wrap(v - cam, box);
	vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	float d = length(vp);
	// 아주 가까운 송이(화면을 가리는 큰 얼룩)와 상자 끝(갑자기 나타남)은 옅게
	fade = smoothstep(1.2, 3.0, -vp.z) * (1.0 - smoothstep(box.x * 0.32, box.x * 0.48, d));
	vp.xy += VERTEX.xy * size * (0.7 + 0.6 * fract(s.z * 7.13));
	VERTEX = vp;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint;
	ALPHA = (1.0 - smoothstep(0.25, 1.0, r)) * amount * fade;
}
