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
uniform float drift = 0.0;            // 구름이 흐른 거리(world.gd 가 조금씩 늘림. TIME 을 쓰면 하늘을 매 프레임 다시 그려 폰에 무거움)
uniform float top_deepen = 0.14;      // 꼭대기를 이만큼 짙고 푸르게(그래픽 올리기 9)
// 바닥 빛(ambient)을 셈하는 하늘. 보이는 하늘과 따로 둠(AT_CUBEMAP_PASS).
// 위는 밝은 보랏빛, 옆은 조금 어둡게, 아래는 더 어둡고 따뜻하게. 그늘에서도 덩이의 위아래가 갈려 꼴이 읽힘
uniform vec3 amb_top : source_color = vec3(0.62, 0.58, 0.78);
uniform vec3 amb_side : source_color = vec3(0.52, 0.48, 0.66);
uniform vec3 amb_bottom : source_color = vec3(0.36, 0.30, 0.34);

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.55 + vn(p * 2.03 + 7.0) * 0.3 + vn(p * 4.1 + 3.0) * 0.15; }

void sky() {
	vec3 d = normalize(EYEDIR);
	if (AT_CUBEMAP_PASS) {
		float ea = d.y;
		COLOR = ea > 0.0 ? mix(amb_side, amb_top, smoothstep(0.0, 0.7, ea)) : mix(amb_side, amb_bottom, smoothstep(0.0, -0.5, ea));
	} else {
		float e = d.y;
		vec3 c;
		if (e > 0.0) {
			// 꼭대기 쪽은 빛깔표의 하늘 위보다 조금 짙고 푸름(희끄무레하지 않게). 지평선 띠는 그대로
			vec3 zen = top_color * mix(vec3(1.0), vec3(0.78, 0.86, 1.03), top_deepen / 0.14);
			c = mix(horizon_color, top_color, pow(smoothstep(0.0, 0.42, e), 0.6));
			c = mix(c, zen, smoothstep(0.04, 0.5, e));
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
			// 구름은 하늘 높이의 평평한 판에 있다고 보고 그 자리를 셈(d.xz / e). 수평선 쪽은 판이 멀어 잘게 모이고,
			// 너무 낮은 곳(e < 0.04)은 그리지 않고 옅게 사라지게 함. 예전 셈(d.xz / (e + 0.18))은 수평선과 해 쪽에서
			// 덩이가 위아래로 길게 늘어져 흰 줄기처럼 보였음(바닷가 세션이 찾음, 12월 6일). 덩이 하나가 화면을 덮지 않게 조금 잘게(1.3)
			vec2 p = d.xz / max(e, 0.04) * 0.55 + vec2(drift, drift * 0.35);
			vec2 q = p * 1.15;
			float n = fbm(q);
			// 덩이: 가장자리를 조금 또렷하게(그림처럼 둥근 덩이로 읽히게. 그래픽 올리기 9)
			float cl = smoothstep(0.55, 0.61, n) * smoothstep(0.04, 0.2, e);
			// 밝은 쪽: 해 쪽으로 옮긴 자리의 잡음과 견줌. 그늘 쪽: 수평선 쪽(화면 아래) 가장자리가 어두움
			float n2 = fbm(q + sd.xz * 0.12);
			vec2 out_dir = d.xz / max(length(d.xz), 0.001);
			float n3 = fbm(q + out_dir * 0.2);
			float lit = clamp(0.62 + (n - n2) * 6.0 + pow(s, 3.0) * 0.25, 0.0, 1.0);
			float bottom = clamp((n - n3) * 7.0, 0.0, 1.0);
			lit *= 1.0 - bottom * 0.6;
			vec3 cc = mix(cloud_shade * 0.9, cloud_lit * 1.12, lit);
			// 해 쪽 가장자리의 밝은 테
			float edge = smoothstep(0.53, 0.565, n) * (1.0 - smoothstep(0.565, 0.6, n));
			cc += sun_glow * edge * pow(s, 4.0) * 0.5;
			c = mix(c, cc, cl * min(cloud_amt * 1.2, 1.0));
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
}
