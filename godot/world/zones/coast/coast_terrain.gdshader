// 바닷가 땅. 들녘 땅 셰이더(world/terrain.gdshader)에서 눈과 바퀴 자국을 빼고 젖은 갯벌을 물때에 맞춰 셈함.
// 들녘은 물에서 위로 갈수록 마르지만, 바닷가는 방금 드러난 갯벌이 가장 젖고 물에서 멀어질수록 마름.
// 물높이(water_level, 미터)는 물때마다 장면에서 넣음. 사진 같은 잔잡음 없음(그림 방향). 은은한 얼룩과 결, 갯벌의 물결 자국은 그래픽 올리기 8.
shader_type spatial;
// GD-0 바닷가의 땅: 칸 종류마다 다른 바닥. 종류는 꼭짓점 빛깔(칸의 looks 빛)로 가르므로 값을 따로 넘기지 않음
// - 모래와 모래 언덕: 마른 모래알 결, 물에서 먼 높은 곳은 바람 물결(잘게 비스듬한 줄), 물가는 파도 물결 자국
// - 섞인 바닥: 모래 조각과 뻘 조각이 얼룩덜룩, 조개껍데기 부스러기
// - 펄: 젖은 윤기(하늘빛이 비침), 고인 물웅덩이, 작은 구멍. 갯골 바닥: 가장 젖고 매끈함
// 땅 무늬(ground_det)는 terrain.gd 가 이미 넣는 것을 씀. 잔결(가까운 곳)은 grain 이 0 이면(폰 낮음) 끔
// 가꾸는 화면: 물에 잠긴 땅에서는 칸의 금을 긋지 않고 물 면(tide_water.gdshader)이 그음
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

uniform float water_level = -0.135;       // 미터. 물때가 바꿈
uniform float wet_band = 0.45;            // 미터. 물높이 위로 이만큼까지 젖음
// GD-0 look-soft: 젖은 빛을 보랏빛(0.46, 0.44, 0.46)에서 따뜻한 회색으로, 넓은 얼룩의 서늘한 쪽을 보랏빛(0.94, 0.92, 0.99)에서 어두운 회색으로.
// 모래, 섞인 바닥, 펄이 한 분홍빛 갈색으로 모이던 것을 풀고, 넓은 갯벌에 마른 곳과 젖은 곳의 큰 얼룩이 보이게
uniform vec3 wet_color : source_color = vec3(0.45, 0.43, 0.42);
uniform vec3 warm_tint : source_color = vec3(1.05, 0.99, 0.87);
uniform vec3 cool_tint : source_color = vec3(0.9, 0.89, 0.89);
uniform float fade_on = 0.0;
uniform float fade_r0 = 11.7;
uniform float fade_r1 = 19.3;
uniform vec3 fade_color : source_color = vec3(0.95, 0.86, 0.76);
uniform sampler2D ground_det : filter_linear_mipmap, repeat_enable;   // world_tex.gd 의 땅 무늬(terrain.gd 가 넣음)
uniform float sheen = 0.8;                // 젖은 갯벌의 윤기(반사 세기). 0 이면 예전처럼 반사 없음. GD-0 look-soft 에서 0.5 에서 올림
uniform float shells = 1.0;               // 조개껍데기 부스러기와 펄의 구멍(0 이면 끔)
// 촘촘한 질감(GD-46 세 구역, 12월 20일): 재질 그림 묶음(assets/textures/rich)의 모래(14), 갯벌 펄(15)을 가까운 땅(16~36m 안)에 입힘.
// 0 이면 예전 그대로(폰 낮음은 world.gd 가 끔)
uniform float rich_ground = 0.0;
uniform sampler2DArray rich_alb : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rich_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wn_v;

#include "res://world/ground_detail.gdshaderinc"
#include "res://world/tend_land.gdshaderinc"

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn_v = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 c = to_linear(COLOR.rgb);
	// 칸 종류의 몫(0~1). 모래 e5cd9e, 모래 언덕 ebd9a8 은 밝고, 섞인 바닥 b5a184 는 가운데, 펄 7e6b5c 는 어둡고 붉으며 갯골 5f7476 은 푸름
	float lum = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	float w_sand = smoothstep(0.68, 0.78, lum);
	float w_chan = smoothstep(0.01, 0.07, COLOR.b - COLOR.r) * (1.0 - w_sand);
	float w_mud = (1.0 - smoothstep(0.5, 0.6, lum)) * (1.0 - w_chan);
	float w_mix = clamp(1.0 - w_sand - w_chan - w_mud, 0.0, 1.0);
	float above = wpos.y - water_level;
	float dry = smoothstep(0.12, 0.5, above);
	vec4 det_far = texture(ground_det, wpos.xz * 0.14);
	vec4 det_near = texture(ground_det, wpos.xz * 0.68);
	float fw = length(fwidth(wpos.xz));
	float near = grain * (1.0 - smoothstep(0.05, 0.14, fw));
	float big = vn(wpos.xz / 26.0) * 0.65 + vn(wpos.xz / 11.0 + 7.0) * 0.35;
	c *= mix(cool_tint, warm_tint, smoothstep(0.25, 0.75, big));
	c = ground_detail(c, wpos.xz);
	vec2 tilt = vec2(0.0);
	// 섞인 바닥: 밝은 모래 조각과 어두운 뻘 조각이 얼룩덜룩(0.5~2m). 판의 대부분이 이 칸이라 조각의 밝기 차를 키움(GD-0 look-soft, 0.88~1.07 에서 0.78~1.1)
	float mosaic = smoothstep(0.36, 0.66, det_far.a * 0.8 + det_near.r * 0.35 - 0.07);
	c *= mix(vec3(1.0), mix(vec3(0.78, 0.76, 0.75), vec3(1.1, 1.07, 1.0), mosaic), w_mix);
	// 모래: 모래알의 굵은 얼룩과 고운 결(마를수록 또렷)
	c *= 1.0 + (det_near.b - 0.5) * 0.07 * w_sand;
	if (near > 0.001) {
		float fine = texture(ground_det, wpos.xz * 2.15).r;
		c *= 1.0 + (fine - 0.5) * 0.22 * (w_sand * (0.4 + 0.6 * dry) + w_mix * 0.5) * near;
	}
	// 바람 물결: 물에서 먼 마른 모래(언덕)에 잘고 비스듬한 줄(0.22m). 바람 맞는 쪽은 완만하고 등진 쪽은 가파름(노멀로만)
	float wind_k = w_sand * smoothstep(0.2, 0.6, above) * near;
	if (wind_k > 0.001) {
		vec2 wd = vec2(0.95, 0.31);
		float ph = (dot(wpos.xz, wd) + (det_far.a - 0.5) * 1.4) / 0.3;
		float saw = fract(ph);
		float slope = saw < 0.7 ? 0.7 : -1.6;
		float crest = smoothstep(0.35, 0.6, det_far.r);
		tilt += wd * slope * 0.18 * wind_k * crest;
		c *= 1.0 + sin(ph * 6.2831853) * 0.045 * wind_k * crest;
	}
	// 파도 물결 자국: 물이 빠지며 남긴 잔물결 줄(0.5m 간격). 줄이 크게 굽이지고 군데군데 끊김. 젖은 모래와 섞인 바닥에서 또렷하고 펄은 옅음
	float rk = grain * detail * (1.0 - smoothstep(0.05, 0.12, fw));
	if (rk > 0.001) {
		vec2 rp = wpos.xz + vec2(gd_noise(wpos.xz / 2.5), gd_noise(wpos.xz / 2.5 + 31.0)) * 1.6;
		vec2 rd = vec2(0.9, 0.45);
		float band = sin(dot(rp, rd) * 12.0);
		float crest = gd_noise(vec2(rp.x * 0.45 - rp.y * 0.9, rp.x * 0.9 + rp.y * 0.45) * 1.8);
		float patchy = smoothstep(0.4, 0.75, gd_noise(wpos.xz / 4.5 + 9.0)) * smoothstep(0.3, 0.6, crest);
		float rs = 0.06 + 0.05 * (w_sand * (1.0 - dry) + w_mix);
		c *= 1.0 - smoothstep(0.4, 1.0, band) * rs * patchy * rk;
		tilt += rd * cos(dot(rp, rd) * 12.0) * (0.05 + 0.12 * (w_sand * (1.0 - dry) + w_mix)) * patchy * rk;
	}
	// 펄: 고인 물웅덩이(낮은 곳이 거울처럼)와 갯골 바닥의 결
	float puddle = (w_mud + w_chan * 0.6) * (1.0 - smoothstep(0.34, 0.42, det_far.a + (det_near.r - 0.5) * 0.25));
	c *= 1.0 - puddle * 0.22;
	c *= 1.0 - w_chan * (det_far.g - 0.5) * 0.12;
	// 조개껍데기 부스러기(섞인 바닥, 모래의 물가 띠)와 펄의 작은 구멍. 가까운 곳만
	float sk = shells * (1.0 - smoothstep(0.03, 0.09, fw));
	if (sk > 0.001) {
		float clump = smoothstep(0.45, 0.65, det_far.r + det_near.a * 0.3 - 0.15);
		float shell = smoothstep(0.962, 0.982, det_near.b) * (w_mix + w_sand * (1.0 - dry) * 0.6) * clump * sk;
		vec3 sc = det_near.r > 0.5 ? vec3(0.9, 0.86, 0.78) : vec3(0.42, 0.44, 0.5);
		c = mix(c, sc, shell * 0.85);
		float hole = (1.0 - smoothstep(0.012, 0.024, det_near.b)) * w_mud * sk;
		c *= 1.0 - hole * 0.55;
	}
	// 촘촘한 질감: 모래는 고운 알갱이와 조개껍데기 부스러기(0.8m 에 한 장), 펄은 갯지렁이 똥 무더기와 게 구멍, 가는 물길(1.4m 에 한 장).
	// 섞인 바닥은 모래 조각과 펄 조각(mosaic)을 따라 둘을 나눠 입힘. 펄의 고인 곳(그림의 A 가 낮은 곳)은 더 번들거림
	float r_pool = 0.0;
	float rich_k = rich_ground * (1.0 - smoothstep(16.0, 36.0, length(CAMERA_POSITION_WORLD - wpos)));
	if (rich_k > 0.001) {
		float sand_w = w_sand + w_mix * mosaic;
		float mud_w = w_mud + w_chan + w_mix * (1.0 - mosaic);
		if (sand_w > 0.01) {
			vec4 sa = texture(rich_alb, vec3(wpos.xz / 0.8, 14.0));
			vec4 sn = texture(rich_nrm, vec3(wpos.xz / 0.8, 14.0));
			c *= mix(vec3(1.0), sa.rgb * 2.0, sand_w * rich_k);
			tilt += (sn.xy * 2.0 - 1.0) * 0.7 * sand_w * rich_k;
		}
		if (mud_w > 0.01) {
			vec2 mq = wpos.xz / 1.4 + (det_far.rg - 0.5) * 0.25;
			vec4 ma = texture(rich_alb, vec3(mq, 15.0));
			vec4 mn = texture(rich_nrm, vec3(mq, 15.0));
			c *= mix(vec3(1.0), ma.rgb * 2.0, mud_w * rich_k);
			tilt += (mn.xy * 2.0 - 1.0) * 0.9 * mud_w * rich_k;
			r_pool = (1.0 - smoothstep(0.2, 0.5, ma.a)) * mud_w * rich_k;
		}
	}
	// 젖은 갯벌: 물 가까이가 가장 어둡고 매끈하고, 물높이 위 wet_band 에서 마른 빛으로
	float wet = 1.0 - smoothstep(0.03, wet_band, above + (gd_noise(wpos.xz * 0.9) - 0.5) * 0.12);
	c = mix(c, c * wet_color * 1.5, wet * 0.85);
	// 물가 바로 위는 물이 고여 더 짙음
	c *= 1.0 - (1.0 - smoothstep(0.0, 0.06, above)) * 0.15;
	// 젖은 윤기: 펄과 갯골, 웅덩이는 하늘빛이 비치고, 젖은 모래는 조금. 마른 곳은 반사 없음(예전과 같음)
	float gloss = clamp(wet * (0.75 * w_mud + 0.9 * w_chan + 0.45 * w_mix + 0.35 * w_sand) + puddle * (0.4 + 0.6 * wet), 0.0, 1.0);
	gloss = max(gloss, r_pool * (0.3 + 0.35 * wet));
	tilt *= 1.0 - 0.6 * gloss;
	vec3 wnorm = normalize(normalize(wn_v) + vec3(tilt.x, 0.0, tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);
	// 가꾸는 화면: 구역의 테두리와 칸의 금, 구역 밖을 조금 가라앉힘(world/tend_land.gdshaderinc). 물에 잠긴 곳의 금은 물 면이 그음
	vec2 tl_info;
	c = tend_land_k(c, wpos.xz, 2.7, smoothstep(-0.012, 0.004, above), tl_info);
	float f = fade_on * smoothstep(fade_r0, fade_r1, length(wpos.xz));
	float hz = tend_haze(wpos.xz);
	ALBEDO = c * (1.0 - f) * (1.0 - hz);
	EMISSION = (fade_color * f) * (1.0 - hz) + tl_haze_color * hz;
	ROUGHNESS = mix(1.0, 0.18, gloss);
	SPECULAR = sheen * gloss * (1.0 - hz);
}
