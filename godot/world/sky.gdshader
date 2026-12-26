// 실사적인 겨울 하늘: 레일리·미 대기 산란 그라데이션, 층진 입체 구름(자가 그림자와 은빛 가장자리), 상층 권운, 밤하늘 별.
// 구름 흐름은 world.gd 가 0.25초마다 drift 로 넘김(하늘 셰이더는 매 프레임 재렌더를 피하기 위해 시간 변수를 쓰지 않음).
shader_type sky;
render_mode use_debanding;

uniform vec3 top_color : source_color = vec3(0.42, 0.56, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.95, 0.85, 0.75);
uniform vec3 ground_color : source_color = vec3(0.95, 0.86, 0.76);
uniform vec3 sun_dir = vec3(-0.8, 0.3, 0.3);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.78, 0.55);
uniform float glow_amt = 0.5;
uniform float disk_amt = 1.0;
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.96, 0.92);
uniform vec3 cloud_shade : source_color = vec3(0.68, 0.72, 0.82);
uniform float cloud_amt = 0.82;
uniform float stars = 0.0;
uniform float drift = 0.0;
uniform float top_deepen = 0.22;
// PBR 바닥빛과 반사 셈용 하늘(AT_CUBEMAP_PASS). 위는 서늘한 하늘빛, 지평선은 따뜻한 대기, 해 쪽은 빛기둥, 아래는 어두운 대지 반사
uniform vec3 amb_top : source_color = vec3(0.56, 0.62, 0.80);
uniform vec3 amb_side : source_color = vec3(0.52, 0.52, 0.64);
uniform vec3 amb_bottom : source_color = vec3(0.32, 0.28, 0.26);
// 지평선의 뭉게구름 띠(GD-0 rich). 코드로 구운 그림(tools/bake_tex/rich_tex.py 의 cloud_bank): R 덮음의 거리장, G 틈새 그늘, BA 법선.
// 가로는 방위 한 바퀴, 세로는 지평선에서 bank_top(라디안)까지. bank_amt 0 이면 그리지 않음(들녘만 켬. world.gd 가 구역의 env_values 에서 읽음)
uniform sampler2D cloud_bank : filter_linear_mipmap, repeat_enable;
uniform float bank_amt = 0.0;
uniform float bank_top = 0.5236;
uniform float bank_turn = 0.0;    // 띠를 돌리는 각(0~1)
// 시야를 좁힌 정도(0 맨눈, 1 쌍안경. world.gd 의 _sync_zoom). 0이면 띠를 한 번만 읽어 예전과 화소까지 같음
uniform float zoom = 0.0;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm4(vec2 p) {
	float v = vn(p) * 0.50;
	p = p * 2.03 + vec2(7.3, 3.1);
	v += vn(p) * 0.26;
	p = p * 2.07 + vec2(2.7, 9.4);
	v += vn(p) * 0.14;
	p = p * 2.05 + vec2(5.1, 1.9);
	v += vn(p) * 0.10;
	return v;
}

// 띠 그림을 부드럽게 읽음(반 크기 밉맵에서 3차 B-스플라인, 겹마다 네 번 읽기). 쌍안경에서는 그림의 한 칸이 화면의 서너 화소로 커져서,
// 그냥 읽으면 칸의 모서리가 가장자리에 톱니로 드러남. 원래 크기에서 고르면 톱니가 반쯤 남아 반 크기를 읽음
vec4 bank_smooth(vec2 uv) {
	vec2 sz = vec2(textureSize(cloud_bank, 1));
	vec2 p = uv * sz - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = 1.0 - g0;
	vec2 a = (p - 0.5 + w1 / g0) / sz;
	vec2 b = (p + 1.5 + w3 / g1) / sz;
	// 세로는 되풀이하지 않음: 맨 위와 맨 아래 칸 안에 붙듦(반대쪽 끝이 섞이지 않게)
	float lo = 0.5 / sz.y;
	a.y = clamp(a.y, lo, 1.0 - lo);
	b.y = clamp(b.y, lo, 1.0 - lo);
	return mix(
		mix(textureLod(cloud_bank, b, 1.0), textureLod(cloud_bank, vec2(a.x, b.y), 1.0), g0.x),
		mix(textureLod(cloud_bank, vec2(b.x, a.y), 1.0), textureLod(cloud_bank, a, 1.0), g0.x), g0.y);
}

// 구름 띠 한 겹의 빛깔과 덮음. uv.y 는 위가 0(그림의 위), haze 는 먼 겹을 공기빛에 잠그는 몫
vec4 bank_layer(vec2 uv, vec3 d, vec3 sd, vec3 hor_c, float haze, float edge0) {
	if (uv.y < 0.0 || uv.y > 1.0) {
		return vec4(0.0);
	}
	vec4 cb = textureLod(cloud_bank, uv, 0.0);
	if (zoom > 0.0) {
		cb = mix(cb, bank_smooth(uv), zoom);
	}
	// 덮음은 거리장(0.5 가 가장자리): 화면 화소 폭으로 잘라 또렷하게
	float fw = max(fwidth(cb.r) * 0.85, 0.012);
	float a = smoothstep(edge0 - fw, edge0 + fw, cb.r);
	if (a < 0.002) {
		return vec4(0.0);
	}
	vec3 dh = normalize(vec3(d.x, 0.0, d.z) + vec3(1e-5, 0.0, 0.0));
	vec3 toward = -dh;
	vec3 right_u = vec3(dh.z, 0.0, -dh.x);
	vec2 nxy = (cb.ba * 2.0 - 1.0) * 1.35;
	nxy *= min(1.0, 0.97 / max(length(nxy), 1e-4));
	vec3 N = normalize(right_u * nxy.x + vec3(0.0, 1.0, 0.0) * nxy.y + toward * sqrt(max(1.0 - dot(nxy, nxy), 0.0)));
	float ndl = dot(N, sd);
	// 해 쪽 면은 희게, 등진 면과 아래로 향한 면은 푸른 잿빛(하늘빛을 받음). 덩이 사이 골과 밑동은 G(틈새 그늘)로 짙게
	float lit = smoothstep(-0.3, 0.75, ndl);
	float sky_l = clamp(nxy.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 shade_c = mix(cloud_shade * 0.6, mix(cloud_shade, top_color, 0.4) * 1.06, sky_l);
	vec3 cc = mix(shade_c, cloud_lit * 1.22, lit);
	cc *= mix(1.0, cb.g, 0.55 + 0.35 * (1.0 - lit));
	// 가장자리 가까이(얇은 곳): 해 쪽은 밝은 빛 테, 해를 등지면 은빛
	float thin = 1.0 - smoothstep(edge0, edge0 + 0.4, cb.r);
	// 해를 등진 구름: 가장자리 안쪽으로 넓게 빛이 비쳐 듦(투과)
	float back_wide = pow(max(dot(d, sd), 0.0), 3.0) * (1.0 - smoothstep(edge0, 1.0, cb.r)) * (1.0 - haze);
	cc += sun_glow * back_wide * 0.35 * (1.0 - stars);
	float day_k = (1.0 - stars) * smoothstep(-0.05, 0.25, sd.y);
	cc += cloud_lit * thin * smoothstep(0.05, 0.6, ndl) * 0.24 * day_k;
	float back = pow(max(dot(d, sd), 0.0), 5.0);
	cc += sun_glow * thin * back * 0.75 * (1.0 - stars) * (1.0 - haze);
	// 밑동은 지평선 공기에 잠기고, 먼 겹은 통째로 옅게
	float hgt = 1.0 - uv.y;
	cc = mix(hor_c, cc, (0.55 + 0.45 * smoothstep(0.0, 0.16, hgt)) * (1.0 - haze));
	return vec4(cc, a * (1.0 - haze * 0.25));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 sd = normalize(sun_dir);
	float s = max(dot(d, sd), 0.0);

	if (AT_CUBEMAP_PASS) {
		// PBR 반사와 환경광용 물리적 돔: 위쪽 하늘·따뜻한 지평선·해 방향 반사 로브·대지 반사
		float ea = d.y;
		vec3 dome;
		if (ea > 0.0) {
			dome = mix(mix(amb_side, horizon_color * 0.72, 0.35), amb_top, pow(smoothstep(0.0, 0.78, ea), 0.7));
			dome += sun_glow * (pow(s, 8.0) * 0.35 + pow(s, 48.0) * 0.7) * glow_amt * (1.0 - stars * 0.7);
		} else {
			dome = mix(amb_side * 0.82, amb_bottom, smoothstep(0.0, -0.55, ea));
		}
		COLOR = dome;
	} else {
		float e = d.y;
		vec3 c;
		if (e > 0.0) {
			// 레일리 대기 그라데이션: 천정은 맑고 짙은 겨울 코발트빛, 지평선 쪽은 따스한 공기 띠
			vec3 zen = top_color * mix(vec3(1.0), vec3(0.62, 0.76, 1.04), top_deepen / 0.22);
			// 해 반대쪽 지평선은 조금 서늘하게, 해 쪽 지평선은 따스하게(대기 비대칭 산란)
			float sun_az = clamp(dot(normalize(d.xz + vec2(1e-5)), normalize(sd.xz + vec2(1e-5))) * 0.5 + 0.5, 0.0, 1.0);
			vec3 hor_dir = mix(horizon_color * vec3(0.92, 0.95, 1.04), horizon_color * vec3(1.04, 0.99, 0.94), sun_az * (1.0 - stars));
			c = mix(hor_dir, top_color, pow(smoothstep(0.0, 0.44, e), 0.56));
			c = mix(c, zen, smoothstep(0.08, 0.65, e));
			// 지평선 바로 위의 얇은 안개빛 띠
			float haze_band = exp(-e * 11.0) * (1.0 - stars * 0.65);
			c = mix(c, hor_dir * 1.04, haze_band * 0.42);
		} else {
			c = mix(horizon_color, ground_color, smoothstep(0.0, -0.07, e));
		}

		// 미(Mie) 전방 산란 해무리와 선명한 태양 원반
		float above = smoothstep(-0.08, 0.04, e);
		float mie = pow(s, 4.0) * 0.26 + pow(s, 22.0) * 0.36 + pow(s, 140.0) * 0.55;
		c += sun_glow * mie * glow_amt * above;
		c = mix(c, sun_glow * 2.2 + vec3(0.5), smoothstep(0.99935, 0.99975, s) * disk_amt * above);

		// 다층 겨울 구름: 상층 새털구름(권운) + 중층 입체 층적운
		if (e > 0.008) {
			float persp = smoothstep(0.015, 0.22, e);
			// 1) 상층 권운(길게 뻗은 얇은 겨울 구름결)
			vec2 cp = d.xz / (e + 0.10) * 0.85 + vec2(drift * 0.6, drift * 0.22);
			vec2 cwarp = vec2(fbm4(cp * 0.7), fbm4(cp * 0.7 + vec2(4.2, 1.8))) * 0.45;
			float cirrus = fbm4(vec2(cp.x * 1.7 + cp.y * 0.45, cp.y * 0.55 - cp.x * 0.2) + cwarp);
			float cirrus_m = smoothstep(0.56, 0.76, cirrus) * persp * 0.36 * cloud_amt;
			vec3 cirrus_c = mix(cloud_lit, sun_glow * 1.1 + vec3(0.15), pow(s, 3.0) * 0.35);
			c = mix(c, cirrus_c, cirrus_m * (1.0 - stars * 0.75));

			// 2) 중층 입체 구름: 도메인 왜곡 FBM + 해 방향 자가 그림자 + 은빛 가장자리 산란
			vec2 p = d.xz / max(e + 0.03, 0.06) * 0.48 + vec2(drift, drift * 0.32);
			vec2 warp = vec2(vn(p * 1.4 + 2.3) - 0.5, vn(p * 1.4 + 8.7) - 0.5) * 0.38;
			vec2 q = p * 1.12 + warp;
			float n = fbm4(q);
			float cl = smoothstep(0.51, 0.67, n) * smoothstep(0.03, 0.20, e);
			// 해 쪽 2단계 샘플로 구름 자체 그림자와 밝은 윗면 표현
			vec2 step_dir = sd.xz * 0.10;
			float n_s1 = fbm4(q + step_dir);
			float n_s2 = fbm4(q + step_dir * 2.2);
			float self_sh = clamp((n - n_s1) * 4.2 + (n - n_s2) * 2.2, -0.5, 0.65);
			// 구름 밑면은 지평선 방향으로 서늘한 그늘
			vec2 out_dir = d.xz / max(length(d.xz), 0.001);
			float n_bot = fbm4(q + out_dir * 0.16);
			float bottom = clamp((n - n_bot) * 4.8, 0.0, 1.0);
			float lit = clamp(0.56 + self_sh * 0.9 - bottom * 0.38 + pow(s, 3.0) * 0.22, 0.0, 1.0);
			vec3 cc = mix(cloud_shade * 0.86, cloud_lit * 1.10, lit);
			// 해 쪽 구름 얇은 테두리의 은빛 전방 산란(silver lining)
			float thin_edge = smoothstep(0.49, 0.57, n) * (1.0 - smoothstep(0.57, 0.68, n));
			cc += sun_glow * thin_edge * (pow(s, 4.0) * 0.55 + pow(s, 18.0) * 0.75) * (1.0 - stars);
			// 먼 지평선 구름은 대기 색으로 자연스럽게 스며듦
			cc = mix(horizon_color, cc, smoothstep(0.02, 0.26, e));
			c = mix(c, cc, cl * min(cloud_amt * 1.05, 0.96));
		}

		// 지평선의 뭉게구름 띠(둘째 판): 앞뒤 두 겹. 뒤 겹은 같은 그림을 반 크기로(한 바퀴에 두 번) 낮게 읽어 공기에 잠기게, 앞 겹을 위에 덮음
		if (bank_amt > 0.0 && e > -0.02 && e < bank_top) {
			float elev = asin(clamp(e, -1.0, 1.0));
			float az = atan(d.x, d.z) / 6.2831853 + 0.5 + bank_turn + drift * 0.0025;
			float sun_az2 = clamp(dot(normalize(d.xz + vec2(1e-5)), normalize(sd.xz + vec2(1e-5))) * 0.5 + 0.5, 0.0, 1.0);
			vec3 hor_c = mix(horizon_color * vec3(0.92, 0.95, 1.04), horizon_color * vec3(1.04, 0.99, 0.94), sun_az2 * (1.0 - stars));
			vec4 back_l = bank_layer(vec2(az * 2.0 + 0.37, 1.0 - elev / (bank_top * 0.5)), d, sd, hor_c, 0.45, 0.66);
			c = mix(c, back_l.rgb, back_l.a * bank_amt * (1.0 - stars * 0.5));
			vec4 front_l = bank_layer(vec2(az, 1.0 - elev / bank_top), d, sd, hor_c, 0.0, 0.5);
			c = mix(c, front_l.rgb, front_l.a * bank_amt * (1.0 - stars * 0.5));
		}

		// 밤의 별: 밝기와 빛깔이 조금씩 다른 선명한 별
		if (stars > 0.0 && e > 0.04) {
			vec2 q1 = d.xz / (e + 0.35) * 155.0;
			vec2 iq1 = floor(q1);
			float r1 = h21(iq1);
			float st1 = step(0.986, r1) * smoothstep(0.38, 0.04, length(fract(q1) - 0.5));
			vec3 tint1 = mix(vec3(0.84, 0.90, 1.0), vec3(1.0, 0.93, 0.82), h21(iq1 + 11.3));
			c += tint1 * st1 * stars * smoothstep(0.04, 0.28, e) * (0.45 + 0.85 * h21(iq1 + 3.0));
		}
		COLOR = c;
	}
}
