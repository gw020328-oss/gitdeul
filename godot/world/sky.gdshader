// 하늘. 지평선에서 꼭대기로의 빛깔, 해 둘레의 빛, 몇 덩이 안 되는 둥근 구름. 사진 같은 구름은 쓰지 않음.
// 빛깔은 light_keys.gd 가 때마다 넣음(빛깔표의 하늘 위, 아래).
shader_type sky;
render_mode use_debanding;

uniform vec3 top_color : source_color = vec3(0.66, 0.74, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.85, 0.75);
uniform vec3 ground_color : source_color = vec3(0.95, 0.86, 0.76);
uniform vec3 sun_dir = vec3(-0.8, 0.3, 0.3);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.78, 0.55);
uniform float glow_amt = 0.5;
uniform float disk_amt = 1.0;
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.95, 0.9);
uniform vec3 cloud_shade : source_color = vec3(0.78, 0.74, 0.84);
uniform float cloud_amt = 0.8;
uniform float stars = 0.0;
uniform float drift = 0.0;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.55 + vn(p * 2.03 + 7.0) * 0.3 + vn(p * 4.1 + 3.0) * 0.15; }

void sky() {
	vec3 d = normalize(EYEDIR);
	float e = d.y;
	vec3 c;
	if (e > 0.0) {
		c = mix(horizon_color, top_color, pow(smoothstep(0.0, 0.42, e), 0.6));
	} else {
		c = mix(horizon_color, ground_color, smoothstep(0.0, -0.06, e));
	}
	vec3 sd = normalize(sun_dir);
	float s = max(dot(d, sd), 0.0);
	float above = smoothstep(-0.08, 0.04, e);
	c += sun_glow * (pow(s, 5.0) * 0.32 + pow(s, 40.0) * 0.45) * glow_amt * above;
	c = mix(c, sun_glow * 1.6 + vec3(0.25), smoothstep(0.9993, 0.9997, s) * disk_amt * above);
	// 구름: 둥근 덩이 몇 개. 가장자리는 부드럽지만 안은 고른 빛깔(그림처럼)
	if (e > 0.005) {
		vec2 p = d.xz / (e + 0.18) * 0.9 + vec2(drift, 0.0);
		float n = fbm(p * 0.8);
		float cl = smoothstep(0.56, 0.66, n) * smoothstep(0.01, 0.12, e);
		// 해 쪽으로 조금 옮긴 자리의 잡음으로 안쪽의 밝고 어두움을 흉내 냄
		float n2 = fbm(p * 0.8 + sd.xz * 0.12);
		float lit = clamp(0.55 + (n - n2) * 6.0 + pow(s, 3.0) * 0.4, 0.0, 1.0);
		vec3 cc = mix(cloud_shade, cloud_lit, lit);
		c = mix(c, cc, cl * cloud_amt);
	}
	// 밤의 별: 작고 드문 점
	if (stars > 0.0 && e > 0.05) {
		vec2 q = d.xz / (e + 0.35) * 140.0;
		vec2 iq = floor(q);
		float r = h21(iq);
		float st = step(0.985, r) * smoothstep(0.42, 0.05, length(fract(q) - 0.5));
		c += vec3(0.9, 0.9, 1.0) * st * stars * smoothstep(0.05, 0.3, e) * (0.4 + 0.6 * h21(iq + 3.0));
	}
	COLOR = c;
}
