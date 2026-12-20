// 먼 들과 먼 산: 경사 기반 암벽·침엽수림·눈골 미세 질감 + 먼 들 논배미 구획 + 방향성 대기 원근(공기 산란) + 산등성이 햇빛 테.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec3 air_color : source_color = vec3(0.84, 0.85, 0.90);
uniform vec3 sky_top_color : source_color = vec3(0.45, 0.60, 0.80);
uniform float air_near = 42.0;    // 미터. 여기서부터 대기 원근 시작
uniform float air_far = 230.0;
uniform float air_max = 0.56;
uniform float air_valley = 18.0;  // 미터. 골짜기 낮은 곳에 옅은 안개 고임
// 먼 산이 푸르게 흐려지는 몫(GD-0 rich). 0 이면 예전 그대로. 멀수록 공기 빛이 하늘 위쪽의 푸른빛으로 기울고, 겹마다 한 단씩 옅어짐
uniform float air_blue = 0.0;
uniform float air_boost = 0.0;    // 공기 원근의 세기를 더함(0~1)
uniform float mtn_snow_k = 1.0;   // 높이로 덧얹는 산의 눈(1 예전 그대로. 들녘은 줄여 가까운 겹의 숲빛이 드러나게)
// 먼 높은 산의 또렷한 눈(GD-0 rich 둘째 판. 0 이면 예전 그대로): 높은 겹의 봉우리에 경계가 또렷한 흰 눈, 가파른 골에는 드러난 바위 줄기, 그 높이만 공기를 덜
uniform float mtn_crisp = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.72);
uniform float rim = 0.55;
uniform sampler2D detail_nm : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 wpos;

#include "res://world/tend_land.gdshaderinc"
varying vec3 wn;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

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
	vec3 n = normalize(wn);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 L = normalize(sun_dir);
	vec3 base = COLOR.rgb;

	// 산과 먼 들 구분: 높이 1.8m 이상은 산비탈(바위·숲·눈골), 그 아래는 먼 겨울 들판(논배미 구획)
	float is_mtn = smoothstep(0.6, 3.2, wpos.y);

	// 1) 먼 겨울 들판: 거대한 논배미 패치와 희끗한 눈얼룩으로 단조로운 노란 판 방지
	if (is_mtn < 0.99) {
		vec2 fp = wpos.xz * 0.055;
		vec2 cell = floor(fp);
		vec2 fuv = fract(fp);
		float patch_tone = 0.86 + 0.26 * h21(cell);
		float bund = 1.0 - smoothstep(0.03, 0.08, min(min(fuv.x, 1.0 - fuv.x), min(fuv.y, 1.0 - fuv.y)));
		vec3 plain_c = base * patch_tone;
		plain_c = mix(plain_c, plain_c * 0.78, bund * 0.45);
		base = mix(plain_c, base, is_mtn);
	}

	// 2) 먼 산: 경사도 기반 침엽수림 띠·암벽·눈골 질감 + 지형 미세 법선
	vec2 m_nm = texture(detail_nm, wpos.xz * 0.035 + wpos.y * 0.015).xy * 2.0 - 1.0;
	if (is_mtn > 0.01) {
		float slope = 1.0 - clamp(n.y, 0.0, 1.0);
		float tree_n = vn(wpos.xz * 0.18 + vec2(wpos.y * 0.08, 0.0));
		float crag = vn(wpos.xz * 0.09 - vec2(0.0, wpos.y * 0.16));
		// 완만한 하단~중단 비탈: 어두운 겨울 소나무 숲 결
		float forest_band = (1.0 - smoothstep(0.28, 0.62, slope)) * (1.0 - smoothstep(14.0, 42.0, wpos.y));
		vec3 pine_dark = base * vec3(0.62, 0.68, 0.65);
		vec3 mtn_c = mix(base, pine_dark, forest_band * (0.35 + 0.55 * tree_n));
		// 가파른 경사: 짙은 화강암 암벽 결
		float rock_mask = smoothstep(0.32, 0.58, slope + (crag - 0.5) * 0.18);
		mtn_c = mix(mtn_c, mtn_c * vec3(0.76, 0.75, 0.78), rock_mask * 0.55);
		// 높은 능선과 완만한 골짜기에 자연스레 얹힌 눈
		float snow_n = vn(wpos.xz * 0.08 + 7.1) * 0.6 + vn(wpos.xz * 0.22) * 0.4;
		float mtn_snow = smoothstep(0.45, 0.78, snow_n + smoothstep(10.0, 46.0, wpos.y) * 0.45 - slope * 0.65);
		mtn_c = mix(mtn_c, vec3(0.86, 0.89, 0.95), mtn_snow * 0.45 * mtn_snow_k * smoothstep(4.0, 18.0, wpos.y));
		if (mtn_crisp > 0.0) {
			float high = smoothstep(7.0, 16.0, wpos.y);
			// 골을 따라 흘러내린 바위 줄기(가파른 곳, 위아래로 긴 무늬)
			float gully = vn(vec2(atan(wpos.z, wpos.x) * 26.0, wpos.y * 0.05)) * 0.65 + vn(wpos.xz * 0.12 + 3.0) * 0.35;
			float steep = smoothstep(0.08, 0.28, slope);
			float cover = (wpos.y - 10.0) / 20.0 + (snow_n - 0.5) * 0.5 + (vn(wpos.xz * 0.45 + wpos.y * 0.2) - 0.5) * 0.4 - slope * 1.2 + 0.3 - (gully - 0.5) * 1.0 * steep;
			float sw = max(fwidth(cover) * 1.5, 0.03);
			float cs = smoothstep(0.0, sw, cover) * high;
			vec3 rock_c = base * vec3(0.6, 0.6, 0.64);
			mtn_c = mix(mtn_c, rock_c, high * (0.35 + 0.4 * steep) * mtn_crisp);
			mtn_c = mix(mtn_c, vec3(0.97, 0.98, 1.0), cs * mtn_crisp);
		}
		base = mix(base, mtn_c, is_mtn);
	}

	vec3 wnorm = normalize(vec3(n.x + m_nm.x * (0.12 + 0.24 * is_mtn), n.y, n.z + m_nm.y * (0.12 + 0.24 * is_mtn)));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);

	// 방향성 공기 원근: 해 쪽은 따스한 금빛 안개, 반대쪽은 서늘한 겨울 푸른 산안개, 골짜기는 더 흐릿하게
	float dist = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	float d_t = smoothstep(air_near, air_far, dist);
	float valley_mist = mix(1.42, 0.52, clamp(wpos.y / air_valley, 0.0, 1.0));
	float a = clamp(d_t * (air_max + air_boost * (0.22 + 0.25 * d_t)) * valley_mist, 0.0, 0.86 + air_boost * 0.06);
	a *= 1.0 - mtn_crisp * 0.38 * smoothstep(8.0, 22.0, wpos.y);

	float sun_align = clamp(dot(-V, L), 0.0, 1.0);
	vec3 cool_air = mix(air_color, sky_top_color * 0.92 + vec3(0.08), 0.28);
	vec3 warm_air = mix(air_color, sun_color * 0.95, 0.32 * pow(sun_align, 2.0));
	vec3 haze_col = mix(cool_air, warm_air, pow(sun_align, 1.5));
	// 멀수록 푸른 공기(하늘 위쪽의 빛과 지평선 빛 사이). 해 쪽은 덜 푸름
	vec3 blue_air = mix(air_color, sky_top_color * 1.1 + vec3(0.02, 0.03, 0.05), 0.82);
	haze_col = mix(haze_col, blue_air, clamp(air_blue * smoothstep(0.0, 0.55, d_t) * (1.0 - 0.5 * pow(sun_align, 2.0)), 0.0, 1.0));

	// 해를 마주 보는 산등성이 햇빛 테
	float facing = clamp(dot(wnorm, L) * 0.5 + 0.5, 0.0, 1.0);
	float edge = pow(1.0 - clamp(abs(dot(wnorm, V)), 0.0, 1.0), 2.2);
	vec3 rimc = sun_color * edge * facing * (0.28 + 0.72 * pow(sun_align, 2.0)) * rim * is_mtn;

	// 가꾸는 화면: 판에서 멀어질수록 옅은 안개 빛으로(땅 셰이더와 같은 셈, tend_land.gdshaderinc)
	float hz = tend_haze(wpos.xz);
	ALBEDO = base * (1.0 - a) * (1.0 - hz);
	EMISSION = (haze_col * a + rimc * (1.0 - a * 0.6)) * (1.0 - hz) + tl_haze_color * hz;
	ROUGHNESS = mix(0.92, 0.82, is_mtn);
	SPECULAR = 0.16;
}
