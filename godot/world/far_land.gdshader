// 먼 들과 먼 산(그래픽 올리기 10). 정점 빛깔(sRGB)이 바탕. 빛 받는 방식은 예전 재질과 같음(무광, 감싸는 빛)
// - 공기 원근: 멀수록 하늘 아래쪽 빛(air_color)에 잠김. 골짜기(낮은 곳)는 더 흐리고 봉우리는 또렷해 겹이 갈림
// - 해 쪽 산등성이: 해를 보는 비탈과 능선 가장자리에 햇빛 테. 해를 마주 볼 때(역광) 더 밝음
// 값은 world.gd 의 set_time 이 때마다 넣음
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;

uniform vec3 air_color : source_color = vec3(0.86, 0.84, 0.88);
uniform float air_near = 60.0;    // 미터. 여기서부터 잠기기 시작
uniform float air_far = 240.0;
uniform float air_max = 0.32;
uniform float air_valley = 16.0;  // 미터. 이 높이 아래는 더 흐림
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);   // 해 쪽(월드)
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.72);
uniform float rim = 0.5;

varying vec3 wpos;
varying vec3 wn;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float dist = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	float a = smoothstep(air_near, air_far, dist) * air_max;
	a *= mix(1.35, 0.45, clamp(wpos.y / air_valley, 0.0, 1.0));
	a = clamp(a, 0.0, 0.85);
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 L = normalize(sun_dir);
	float facing = clamp(dot(n, L) * 0.5 + 0.5, 0.0, 1.0);
	float edge = pow(1.0 - clamp(abs(dot(n, V)), 0.0, 1.0), 2.5);
	float back = clamp(dot(-V, L), 0.0, 1.0);
	vec3 rimc = sun_color * edge * facing * (0.3 + 0.7 * back) * rim;
	ALBEDO = COLOR.rgb * (1.0 - a);
	EMISSION = air_color * a + rimc * (1.0 - a);
	ROUGHNESS = 1.0;
}
