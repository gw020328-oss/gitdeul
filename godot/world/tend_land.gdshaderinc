// 가꾸는 화면의 땅(GD-0 넓은 땅 위의 가꿀 구역). 땅 셰이더(terrain.gdshader, 바닷가 coast_terrain.gdshader)가 함께 씀.
// - 가꿀 구역(가운데에서 zone_rings 겹까지의 육각 칸)의 테두리: 안쪽은 밝은 띠, 바깥쪽은 옅은 그늘 띠(눈 위에서도 흙 위에서도 읽힘)
// - 구역 안 칸과 칸 사이의 얇은 금: 어두운 땅에서는 밝게, 눈처럼 밝은 땅에서는 어둡게
// - 구역 밖은 테두리에서 out_ramp(m)에 걸쳐 조금 가라앉음(빛깔을 빼고 어둡게). 구역 안 테두리 가까이는 glow_w(m) 폭으로 조금 밝음
// 칸의 셈은 WorldHex(world_hex.gd)와 같음(뾰족한 꼭짓점이 z 쪽, R 은 가운데에서 꼭짓점). 그물이 아니라 화소마다 셈해 칸의 변이 곧고 그리기 횟수가 늘지 않음
// - 둘레는 판에서 멀어질수록 옅은 안개 빛으로 물러남(tend_haze). 먼 들(far_land.gdshader)도 같은 셈을 씀
// 값은 world.gd 의 TEND_LAND 가 넣음. tend_on 이 0 이면(걷는 화면) 아무것도 바꾸지 않음
uniform float tend_on = 0.0;
uniform float zone_rings = 3.0;
uniform float hex_r = 0.62;
uniform float tl_line = 0.34;
uniform float tl_rim = 0.7;
uniform float tl_line_w = 0.035;
uniform float tl_rim_w = 0.07;
uniform float tl_out_dim = 0.14;
uniform float tl_out_desat = 0.3;
uniform float tl_out_ramp = 1.4;
uniform float tl_glow = 0.08;
uniform float tl_glow_w = 1.2;
// 둘레가 판에서 멀어질수록 옅은 안개 빛으로 물러남(판 가운데에서의 거리, m). 걸을 수 있는 들의 끝(haze_r1)에서 haze_max
uniform float tl_haze_r0 = 14.0;
uniform float tl_haze_r1 = 35.0;
uniform float tl_haze_max = 0.8;
uniform vec3 tl_haze_color : source_color = vec3(0.93, 0.88, 0.8);

float tend_haze(vec2 xz_m) {
	return tend_on * tl_haze_max * smoothstep(tl_haze_r0, tl_haze_r1, length(xz_m));
}

float tl_hex_dist(vec2 a) {
	return (abs(a.x) + abs(a.y) + abs(a.x + a.y)) * 0.5;
}

// 가늘게 그은 금의 덮음(0~1). d: 변까지의 거리(m), w: 반폭(m), px: 화소 하나의 땅 위 크기(m). 화소보다 가늘면 그만큼 옅게
float tl_stroke(float d, float w, float px) {
	float ww = max(w, px * 0.5);
	return (1.0 - smoothstep(ww, ww + px, d)) * clamp(w * 2.0 / max(px, 1e-4), 0.0, 1.0);
}

// line_k: 금과 테두리의 진하기에 곱함(바닷가는 물에 잠긴 땅에서 0, 금은 물 면이 대신 그음. GD-0).
// info.x: 금과 테두리가 덮은 정도(0~1), info.y: 가꿀 구역 안이면 1
vec3 tend_land_k(vec3 c, vec2 xz_m, float u_m, float line_k, out vec2 info) {
	info = vec2(0.0);
	float px = max(length(vec2(dFdx(xz_m.x), dFdy(xz_m.x))), length(vec2(dFdx(xz_m.y), dFdy(xz_m.y))));
	if (tend_on < 0.5) {
		return c;
	}
	vec2 p = xz_m / u_m;
	float R = hex_r;
	float qf = (0.57735027 * p.x - p.y / 3.0) / R;
	float rf = (2.0 / 3.0 * p.y) / R;
	float sf = -qf - rf;
	float q = round(qf);
	float r = round(rf);
	float s = round(sf);
	float dq = abs(q - qf);
	float dr = abs(r - rf);
	float ds = abs(s - sf);
	if (dq > dr && dq > ds) {
		q = -r - s;
	} else if (dr > ds) {
		r = -q - s;
	}
	vec2 cell = vec2(q, r);
	vec2 lp = p - vec2(R * 1.7320508 * (q + r * 0.5), R * 1.5 * r);
	float ri = R * 0.8660254;
	bool inside = tl_hex_dist(cell) <= zone_rings + 0.01;
	// 여섯 변의 바깥 법선(0, 60, ... 300도)과 그 너머 이웃 칸(축 좌표)
	const vec2 NRM[6] = vec2[6](vec2(1.0, 0.0), vec2(0.5, 0.8660254), vec2(-0.5, 0.8660254), vec2(-1.0, 0.0), vec2(-0.5, -0.8660254), vec2(0.5, -0.8660254));
	const vec2 NBR[6] = vec2[6](vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(-1.0, 1.0), vec2(-1.0, 0.0), vec2(0.0, -1.0), vec2(1.0, -1.0));
	float d_line = 1e3;
	float d_rim = 1e3;
	for (int i = 0; i < 6; i++) {
		float e = (ri - dot(lp, NRM[i])) * u_m;
		bool nin = tl_hex_dist(cell + NBR[i]) <= zone_rings + 0.01;
		if (nin != inside) {
			d_rim = min(d_rim, e);
		} else if (inside) {
			d_line = min(d_line, e);
		}
	}
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// 구역 밖: 테두리에서 멀어지며 조금 가라앉음. 구역 안: 테두리 가까이가 조금 밝음(여기가 가꾸는 곳)
	if (!inside) {
		float k = smoothstep(0.0, tl_out_ramp, d_rim);
		c = mix(c, vec3(lum), tl_out_desat * k) * (1.0 - tl_out_dim * k);
	} else {
		float g = 1.0 - smoothstep(0.0, tl_glow_w, d_rim);
		c *= 1.0 + tl_glow * g * g;
	}
	// 칸의 금
	float a_line = tl_stroke(d_line, tl_line_w, px) * tl_line * line_k;
	vec3 lc = mix(mix(c, vec3(0.97, 0.92, 0.82), 0.55), c * 0.7, smoothstep(0.3, 0.55, lum));
	c = mix(c, lc, a_line);
	// 테두리: 안쪽은 밝은 띠, 바깥쪽은 그늘 띠
	float a_rim = tl_stroke(d_rim, tl_rim_w, px) * tl_rim * line_k;
	vec3 rc = inside ? mix(c, vec3(1.0, 0.95, 0.84), 0.7) : c * 0.55;
	c = mix(c, rc, a_rim);
	info = vec2(max(a_line, a_rim), inside ? 1.0 : 0.0);
	return c;
}

// 땅 셰이더가 부르는 꼴. 금과 테두리를 다 그음
vec3 tend_land(vec3 c, vec2 xz_m, float u_m) {
	vec2 info;
	return tend_land_k(c, xz_m, u_m, 1.0, info);
}
