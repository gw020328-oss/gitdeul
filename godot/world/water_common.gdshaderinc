// 물 셰이더 셋(들녘과 숲의 water.gdshader, 바닷가의 tide_water.gdshader, 냇가의 brook_water.gdshader)이 함께 쓰는 몫.
// 살아 움직이는 실사적인 물결, 하늘·구름 비침, 낮은 해의 반짝임 길. Mobile 렌더러에서 한 패스로 가볍게 그림.
// - 물결: 이음매 없는 256x256 노멀맵(WaterTex)을 큰 너울·교차 잔물결·가까운 미세 파문으로 겹침
// - 비침: 반사 방향의 하늘·지평선·구름·해 산란을 셰이더에서 직접 셈(추가 렌더 패스 없음)
// - 해 반짝임: 좁고 날카로운 반짝임 점과 물결 따라 길게 늘어지는 황금빛 반사 길

// 가꾸는 화면에서 판에서 멀어질수록 옅은 안개 빛으로(땅과 같은 셈. 셋 모두 fragment 끝에서 tend_haze 를 씀)
#include "res://world/tend_land.gdshaderinc"

uniform sampler2D wave_nm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 sky_top : source_color = vec3(0.45, 0.60, 0.80);
uniform vec3 sky_hor : source_color = vec3(0.95, 0.86, 0.76);
uniform vec3 sun_dir = vec3(-0.8, 0.4, 0.3);              // 해(밤에는 달)가 있는 쪽, 월드
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.8);
uniform float sun_amt = 2.0;                              // 반짝임의 세기(햇빛 세기를 따름)
uniform float water_detail = 1.0;                         // 0 이면 가벼운 길(폰 낮음): 물결 한 겹, 물결선 없음

float _wc_h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float _wc_vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(_wc_h21(i), _wc_h21(i + vec2(1.0, 0.0)), f.x), mix(_wc_h21(i + vec2(0.0, 1.0)), _wc_h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 물결 무늬 한 겹: 접선 공간의 노멀(xy 기울기)
vec2 wave_tilt(vec2 uv) {
	return texture(wave_nm, uv).xy * 2.0 - 1.0;
}

// 월드의 물 노멀. xz 는 미터, scale 은 물결 한 장의 크기(미터), flow 는 흐르는 쪽과 빠르기(미터/초), amp 는 기울기의 세기
vec3 water_normal(vec2 xz, float scale, vec2 flow, float amp, float t) {
	vec2 a = wave_tilt(xz / scale + flow * t / scale);
	vec2 g = a;
	if (water_detail > 0.5) {
		// 둘째 겹: 조금 작고 비스듬히 교차하는 잔물결
		vec2 f2 = vec2(-flow.y, flow.x) * 0.65 + flow * 0.45;
		vec2 b = wave_tilt(xz / (scale * 0.44) + vec2(0.37, 0.71) - f2 * t / (scale * 0.44));
		// 셋째 겹: 잔바람에 일렁이는 미세 물결(밉맵이 멀리서 자동 완화)
		vec2 f3 = vec2(flow.x * 0.8 - flow.y * 0.5, flow.y * 0.8 + flow.x * 0.5);
		vec2 c = wave_tilt(xz / (scale * 0.19) + vec2(0.13, 0.59) + f3 * t / (scale * 0.19));
		g = a * 0.48 + b * 0.42 + c * 0.24;
	}
	return normalize(vec3(g.x * amp, 1.0, g.y * amp));
}

// 반사 방향 r 쪽의 하늘과 구름빛(sky.gdshader 와 어울리게 지평선·꼭대기·해 산란·구름 반사 포함)
vec3 water_sky(vec3 r) {
	float e = max(r.y, 0.0);
	vec3 col = mix(sky_hor, sky_top, pow(smoothstep(0.0, 0.68, e), 0.7));
	vec3 sd = normalize(sun_dir);
	float s = max(dot(normalize(r), sd), 0.0);
	float up = smoothstep(-0.02, 0.08, sd.y);
	// 해 방향의 부드러운 대기 산란 반사
	col += sun_col * (pow(s, 6.0) * 0.22 + pow(s, 36.0) * 0.35) * min(sun_amt * 0.5, 1.2) * up;
	// 물 위에 은은히 비치는 하늘 구름 무늬
	if (water_detail > 0.5 && e > 0.03) {
		vec2 cp = r.xz / max(e + 0.12, 0.16) * 0.65;
		float cn = _wc_vn(cp) * 0.65 + _wc_vn(cp * 2.1 + 4.3) * 0.35;
		float cm = smoothstep(0.52, 0.72, cn) * smoothstep(0.03, 0.22, e);
		vec3 cloud_col = mix(sky_hor, vec3(1.0), 0.35) * (0.85 + 0.25 * pow(s, 3.0));
		col = mix(col, cloud_col, cm * 0.42);
	}
	return col;
}

// 멀수록 물결을 눌러 줌(먼 물이 잘게 반짝이며 지글거리지 않게). 가까운 5m 안은 그대로
float water_far_calm(vec3 wpos, vec3 cam) {
	return 1.0 / (1.0 + max(length(cam - wpos) - 5.0, 0.0) * 0.055);
}

// 해 반짝임: 좁고 날카로운 반짝임 점과 물결을 따라 퍼지는 빛길
vec3 water_glint(vec3 r, float sharp) {
	float s = max(dot(normalize(r), normalize(sun_dir)), 0.0);
	float up = smoothstep(-0.02, 0.06, sun_dir.y);
	return sun_col * sun_amt * up * (pow(s, 1100.0 * sharp) * 9.0 + pow(s, 140.0 * sharp) * 0.55 + pow(s, 28.0 * sharp) * 0.12);
}

// 물리 기반 슐릭 프레넬(물 F0 ≈ 0.02~0.04, 비스듬할수록 거울처럼 하늘이 비침)
float water_fresnel(vec3 n, vec3 v, float floor_amt) {
	float c = clamp(dot(n, v), 0.0, 1.0);
	return floor_amt + (1.0 - floor_amt) * pow(1.0 - c, 5.0);
}

vec3 world_to_view_normal(mat4 view_matrix, vec3 n) {
	return normalize((view_matrix * vec4(n, 0.0)).xyz);
}
