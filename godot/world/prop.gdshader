// 실사적인 흩뿌린 물건(glb) PBR 재질.
// - PBR(diffuse_burley, specular_schlick_ggx): 나무결·돌 표면·짚 섬유·비닐 광택·눈 결정 등 재질별 거칠기와 미세 노멀
// - 바람 물결(sway): 공간 파동형 돌풍으로 풀·갈대·덤불·나무가 자연스럽게 일렁임
// - 밑동 차폐(AO) + 윗면 겨울 서리(frost) + 식생 역광 투과(BACKLIGHT)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform vec4 albedo : source_color = vec4(1.0);
uniform float vc_srgb = 1.0;      // 정점 빛깔이 sRGB 인가(glb 의 재질 그대로)
uniform float sway = 0.0;         // 꼭대기가 움직이는 폭(m, 크기 1 일 때)
uniform float bend_pow = 2.0;     // 높이에 따른 휨(클수록 꼭대기만)
uniform float sway_speed = 1.0;
uniform float h0 = 0.0;           // 그물의 바닥 높이(로컬)
uniform float h1 = 1.0;           // 그물의 높이(로컬)
uniform float ao = 0.45;          // 밑동 그늘의 세기(0~1)
uniform float ao_len = 0.36;      // 밑동 그늘이 닿는 높이(m)
uniform float tip = 0.0;          // 끝을 밝게(풀)

// PBR 재질별 특성(prop_look.gd 가 물건 종류마다 넣음)
uniform sampler2D prop_nm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float rough_val = 0.78;
uniform float spec_val = 0.38;
uniform float norm_amt = 0.22;    // 미세 노멀 세기
uniform vec2 norm_scale = vec2(2.4, 1.4); // 수평/수직 무늬 배율(나무결·짚은 수직으로 길게)
uniform float frost_amt = 0.08;   // 윗면에 살짝 앉은 겨울 서리
uniform float backlight_amt = 0.0;// 풀·갈대·소나무 잎의 햇빛 역광 투과
uniform float grain_tint = 0.12;  // 표면 미세 명암 변화
uniform float crown_grad = 0.16;  // 아래쪽은 그늘지고 위쪽은 밝은 입체감
uniform float foliage_mode = 0.0; // 1.0 이면 겨울 나무·덤불(바늘잎 역광 투과 + 포슬한 눈)
uniform float no_snow_auto = 0.0; // 1.0 이면 밝은 흰 물건(곤포 비닐 등)을 눈 재질로 바꾸지 않음
// 부드러운 빛(GD-0 look-soft. 값은 prop_look.gd 의 GROUND, SOFT)
uniform float ground_n = 0.0;     // 풀: 법선을 위로 기울여 땅과 같은 빛을 받음(바닥보다 짙은 점으로 찍히지 않게)
uniform float soft_n = 0.0;       // 잎 덩이: 법선을 덩이 가운데에서 바깥쪽으로 기울여 각진 면이 한 덩이로 빛을 받음
uniform float soft_c = 0.65;      // 덩이 가운데의 높이(그물 높이의 몫)
// 촘촘한 질감(GD-0 rich). 갈래: 0 없음(예전 그대로), 1 집(지붕, 회벽, 판자, 유리, 주춧돌), 2 볏짚, 3 돌, 4 나무(껍질, 솔잎), 5 콘크리트 기둥,
// 6 나무로 짠 것(지붕 없음. 판자, 눈, 쇠붙이), 7 비닐(곤포 랩, 비닐하우스)
uniform int rich_kind = 0;
uniform float rich_on = 1.0;      // 품질 단계가 끔(폰 낮음 0)
uniform float rich_tile = 1.0;    // 그림 한 장의 크기 배율(물건 공간 m)
uniform vec3 roof_color : source_color = vec3(0.46, 0.17, 0.11);
uniform float roof_snow = 0.55;   // 지붕 눈이 덮는 정도(0~1, 기왓골부터 쌓임)
uniform float straw_k = 6.0;      // 볏짚 원통 펴기: 한 바퀴에 그림 몇 장
// 다른 구역의 갈래(GD-46 세 구역, 12월 20일): 8 냇돌(물에 닿는 띠가 젖어 짙고 번들거림, 윗면에 이끼), 9 잎나무(껍질, 잎 덩이 층 13. 분홍 꽃은 밝기 무늬만),
// 10 갯바위(층 16, 아래쪽이 젖고 해조).
// 지붕 빛깔이 검정(0)이면 모형의 지붕 빛깔 그대로(냇가 마을 집)
uniform float wet_level = -0.135;  // 냇돌이 젖는 물 높이(m)

#include "res://world/rich_surface.gdshaderinc"

varying float hn;
varying float dy;
varying vec3 wpos;
varying vec3 wn_v;
varying vec3 lpos;
varying float inst_hash;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	if (vc_srgb > 0.5 && !OUTPUT_IS_SRGB) {
		COLOR.rgb = to_linear(COLOR.rgb);
	}
	lpos = VERTEX;
	float y = VERTEX.y - h0;
	hn = clamp(y / max(h1, 0.001), 0.0, 1.0);
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	dy = y * sc.y;
	vec3 o = MODEL_MATRIX[3].xyz;
	inst_hash = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);

	if (sway > 0.0) {
		// 공간 파동형 겨울 바람: 들판을 가로지르는 큰 돌풍 물결과 개체별 잔 떨림
		float ph = o.x * 0.42 + o.z * 0.29;
		float loc_ph = o.x * 2.4 + o.z * 1.8;
		float t = TIME * sway_speed;
		float gust = 0.65 + 0.35 * sin(t * 0.65 - ph);
		float k = pow(hn, bend_pow) * sway * sc.y * gust;
		vec3 w = vec3(
			(sin(t * 1.15 + loc_ph) + 0.32 * sin(t * 2.4 + loc_ph * 1.7) + 0.45) * k,
			0.0,
			cos(t * 0.92 + loc_ph) * 0.48 * k
		);
		mat3 m = mat3(MODEL_MATRIX);
		VERTEX += vec3(dot(m[0], w) / (sc.x * sc.x), dot(m[1], w) / (sc.y * sc.y), dot(m[2], w) / (sc.z * sc.z));
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn_v = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// 법선 휘기는 꼭짓점에서 함(꼭짓점 빛깔과 albedo만 보니 조각마다 셀 까닭이 없음. 조각에서 하면 폰 보통의 가꾸는 화면이 4~5% 무거워졌음)
	if (soft_n > 0.0) {
		// 초록 잎만(줄기의 갈색, 벚꽃, 눈은 그대로)
		vec3 c = COLOR.rgb * albedo.rgb;
		float leafy = smoothstep(-0.01, 0.03, c.g - c.r) * (1.0 - smoothstep(0.55, 0.75, dot(c, vec3(0.333))));
		vec3 sph = normalize(mat3(MODEL_MATRIX) * (lpos - vec3(0.0, h0 + h1 * soft_c, 0.0)));
		wn_v = normalize(mix(wn_v, sph, soft_n * leafy));
	}
	if (ground_n > 0.0) {
		wn_v = normalize(mix(wn_v, vec3(0.0, 1.0, 0.0), ground_n));
	}
}

void fragment() {
	vec3 c = COLOR.rgb * albedo.rgb;
	vec3 wn = normalize(wn_v);
	float cam_dist = length(CAMERA_POSITION_WORLD - wpos);
	float detail_fade = 1.0 - smoothstep(22.0, 68.0, cam_dist);

	// 흰 눈이 얹힌 정점(소나무 눈·지붕 눈 등)은 눈 재질로 자동 분기
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float sat = (max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b))) / max(lum, 0.001);
	float is_snow_v = smoothstep(0.55, 0.78, lum) * (1.0 - smoothstep(0.10, 0.24, sat)) * (1.0 - no_snow_auto);

	// 개체별 자연스러운 미세 색조 변화(완전히 똑같은 복제물 느낌 제거)
	c *= mix(0.92, 1.08, inst_hash);

	// 트리플래너 스타일 미세 표면 결(나무껍질·판자·돌·짚)
	vec2 uv_a = vec2((lpos.x + lpos.z) * norm_scale.x, lpos.y * norm_scale.y);
	vec2 uv_b = vec2(wpos.x * 0.7 + wpos.z * 0.7, wpos.y * 0.9);
	vec3 nm_s = texture(prop_nm, uv_a).rgb;
	vec2 nm_xy = (nm_s.xy * 2.0 - 1.0) * norm_amt * detail_fade;
	float micro_g = nm_s.x - 0.5;
	vec3 wnorm;
	// 촘촘한 질감: 재질 그림의 빛깔 곱, 거칠기, 틈새 그늘. 쓰지 않으면 -1
	float r_rough = -1.0;
	float r_ao = 1.0;
	float r_spec = -1.0;
	if (rich_on > 0.5 && rich_kind > 0) {
		mat3 m3 = mat3(MODEL_MATRIX);
		vec3 n_obj = normalize(transpose(m3) * wn);
		RichFrame fr = rich_frame(lpos, n_obj);
		vec2 uv = rich_uv(lpos, fr) / rich_tile;
		float layer = L_WOOD;
		float bump = 0.9;
		float tex_k = 1.0;   // 빛깔 곱의 세기
		vec3 tint = vec3(1.0);
		bool use_tex = true;
		float sat0 = sat;
		bool mono = false;   // 빛깔 곱을 밝기만(분홍 꽃잎이 잎 층의 풀빛을 입지 않게)
		if (rich_kind == 1 || rich_kind == 6) {
			// 집: 기운 윗면은 지붕, 희고 밝은 면은 회벽, 푸르고 짙은 면은 지붕 끝, 잿빛은 주춧돌, 푸르고 밝으면 유리, 나머지는 판자
			bool house = rich_kind == 1;
			bool is_glass = house && c.b > c.r + 0.05 && lum > 0.1 && lum < 0.75;
			bool is_roof = house && fr.n.y > 0.28 && fr.n.y < 0.985 && hn > 0.42 && !is_glass;
			bool is_trim = house && c.b > c.r * 1.04 && lum < 0.1 && fr.n.y < 0.9;
			if (is_glass) {
				use_tex = false;
				r_rough = 0.06;
				r_spec = 0.75;
			} else if (is_roof || is_trim) {
				layer = L_ROOF;
				uv = uv / 1.2;
				bump = 1.25;
				tint = dot(roof_color, vec3(1.0)) > 0.001 ? roof_color / max(c, vec3(0.02)) : vec3(1.0);
			} else if (is_snow_v > 0.5) {
				layer = L_SNOW;
				uv = uv / 1.6;
				bump = 0.8;
			} else if (lum > 0.36 && sat0 < 0.5) {
				layer = L_PLASTER;
				uv = uv / 1.3;
				bump = 0.9;
			} else if (sat0 < 0.16 && lum > 0.12) {
				layer = L_STONE;
				uv = uv / 0.9;
				bump = 1.1;
			} else {
				layer = L_WOOD;
				uv = vec2(uv.x / 0.85, uv.y / 1.6);
				bump = 1.0;
			}
		} else if (rich_kind == 2) {
			// 볏짚: 세로축을 감아 붙임. 꼭대기의 눈은 눈
			if (is_snow_v > 0.5) {
				layer = L_SNOW;
				uv = lpos.xz / 0.9;
				bump = 0.8;
			} else {
				layer = L_STRAW;
				uv = rich_uv_cyl(lpos, straw_k, 0.55 * rich_tile);
				// 짚 결이 원통의 겉을 따라 서도록 틀을 원통의 가로와 세로로
				vec3 radial = normalize(vec3(lpos.x, 0.0, lpos.z) + vec3(1e-4));
				fr.t = normalize(cross(vec3(0.0, 1.0, 0.0), radial));
				fr.b = normalize(cross(fr.n, fr.t));
				bump = 1.5;
				tex_k = 1.15;
			}
		} else if (rich_kind == 3) {
			layer = is_snow_v > 0.5 ? L_SNOW : L_STONE;
			// 들녘의 돌은 누런 화강암과 밤빛 흙물(꼭짓점 빛깔의 보랏빛 잿빛이 눈빛 아래 푸르게 보이지 않게)
			if (is_snow_v < 0.5) {
				float sl = dot(c, vec3(0.2126, 0.7152, 0.0722));
				tint = mix(vec3(sl) / max(c, vec3(0.02)), vec3(1.0), 0.25) * vec3(1.12, 1.0, 0.84);
			}
			uv = uv / 0.75;
			bump = 1.2;
		} else if (rich_kind == 4) {
			bool green = c.g > c.r * 1.02;
			layer = is_snow_v > 0.5 ? L_SNOW : (green ? L_NEEDLE : L_BARK);
			uv = layer == L_BARK ? vec2(uv.x / 0.55, uv.y / 1.1) : uv / 0.8;
			bump = layer == L_NEEDLE ? 1.1 : 1.3;
		} else if (rich_kind == 8) {
			layer = L_STONE;
			uv = uv / 0.75;
			bump = 1.2;
			tex_k = 0.9;
		} else if (rich_kind == 9) {
			bool blossom = c.r > c.g * 1.06 && c.r > c.b * 1.02 && lum > 0.3;
			bool leafy = c.g > c.r * 1.02 || blossom;
			layer = leafy ? 13.0 : L_BARK;
			uv = leafy ? uv / 0.7 : vec2(uv.x / 0.5, uv.y / 1.0);
			bump = blossom ? 0.5 : (leafy ? 1.0 : 1.3);
			mono = blossom;
		} else if (rich_kind == 11) {
			// 숲 바위: 풀빛 꼭짓점(이끼 갓)은 이끼 방석 층(18), 나머지는 돌 층
			bool mossy = c.g > c.r * 1.04;
			layer = mossy ? 18.0 : L_STONE;
			uv = mossy ? uv / 0.6 : uv / 0.75;
			bump = mossy ? 1.0 : 1.2;
		} else if (rich_kind == 10) {
			// 갯바위: 층 16(퇴적암 결, 따개비, 해조 얼룩). 빛깔은 꼭짓점 빛깔 그대로
			layer = 16.0;
			uv = uv / 0.9;
			bump = 1.3;
		} else if (rich_kind == 7) {
			// 비닐(곤포 랩, 비닐하우스): 감긴 주름. 빛깔은 거의 그대로, 매끈하게 번들거림
			layer = L_SNOW;
			uv = vec2(uv.x / 0.9, uv.y / 0.12);
			bump = 0.55;
			tex_k = 0.35;
		} else if (rich_kind == 5) {
			layer = L_PLASTER;
			uv = vec2(uv.x / 0.8, uv.y / 2.4);
			bump = 0.9;
			tex_k = 1.3;
		}
		if (use_tex) {
			vec4 ta = texture(rich_alb, vec3(uv, layer));
			vec4 tn = texture(rich_nrm, vec3(uv, layer));
			vec3 mulc = ta.rgb * 2.0;
			if (mono) {
				// 꽃잎: 잎 층의 짙은 틈이 때처럼 보이지 않게 밝기 무늬를 4할만, 틈은 밝게
				mulc = mix(vec3(1.0), vec3(max(dot(mulc, vec3(0.2126, 0.7152, 0.0722)), 0.75)), 0.4);
			}
			c = c * tint * mix(vec3(1.0), mulc, tex_k);
			r_rough = rich_kind == 7 ? 0.22 + ta.a * 0.2 : ta.a;
			r_ao = tn.a;
			vec2 n_t = (tn.rg * 2.0 - 1.0);
			vec3 nb = rich_bend(n_obj, fr, n_t, bump);
			// 지붕의 눈: 기왓골(낮은 곳)부터 쌓이고, 처마 쪽으로 갈수록 녹아 기와가 드러남
			if (rich_kind == 1 && layer == L_ROOF && is_snow_v > 0.5) {
				vec4 sa = texture(rich_alb, vec3(uv * 0.7, L_SNOW));
				vec4 sn = texture(rich_nrm, vec3(uv * 0.7, L_SNOW));
				float ridge = smoothstep(0.5, 0.97, hn);
				float blot = texture(rich_nrm, vec3(uv * 0.21 + vec2(0.37, 0.11), L_SNOW)).b;
				float lvl = roof_snow + (ridge - 0.5) * 0.7 + (blot - 0.5) * 1.3 + (sn.b - 0.5) * 0.25 - tn.b * 0.32;
				float cover = smoothstep(0.30, 0.40, lvl);
				vec3 snow_c = vec3(0.93, 0.95, 0.99) * sa.rgb * 2.0;
				c = mix(c, snow_c, cover);
				nb = normalize(mix(nb, rich_bend(n_obj, fr, sn.rg * 2.0 - 1.0, 0.7), cover));
				r_rough = mix(r_rough, 0.6, cover);
				r_ao = mix(r_ao, sn.a, cover);
				is_snow_v = cover;
			}
			// 볏짚(둘째 판): 멀리서도 읽히는 다발의 세로 골, 낟가리의 겹친 단, 새끼줄(굽음이 큰 고리)
			if (rich_kind == 2 && layer == L_STRAW) {
				float curv = (abs(dFdx(wn_v.y)) + abs(dFdy(wn_v.y))) / max(length(fwidth(wpos)), 1e-4);
				float rope_k = smoothstep(9.0, 16.0, curv);
				float ang = atan(lpos.z, lpos.x) * 0.15915494;
				// 다발의 세로 골: 한 바퀴에 straw_k * 9 줄. 골은 짙고 등성이는 밝게, 법선은 골을 따라 옆으로 휨
				float wob = texture(rich_nrm, vec3(vec2(ang * 2.0, lpos.y * 0.35), L_SOIL)).b - 0.5;
				// 낟가리(straw_k 가 큼)는 0.3m 남짓한 단을 엇갈려 쌓음: 단마다 골이 반 칸 어긋나고 단의 아래 끝에 그늘 줄
				bool stack = straw_k > 5.5;
				float tier_y = lpos.y / 0.32 + wob * 0.5;
				float tier = stack ? floor(tier_y) : 0.0;
				float g = ang * straw_k * 9.0 + wob * 0.7 + tier * 0.5;
				float g_aa = 1.0 - smoothstep(0.22, 0.55, fwidth(g));
				float ph = fract(g) * 6.2831853;
				float crest = 0.5 + 0.5 * cos(ph);
				float body = (1.0 - rope_k) * g_aa;
				float gh = fract(sin(floor(g) * 12.9898 + tier * 78.233) * 43758.5453);
				c *= mix(1.0, mix(0.58, 1.1, pow(crest, 0.6)) * mix(0.84, 1.14, gh), 0.9 * body);
				if (stack) {
					float tf = fract(tier_y);
					float t_aa = 1.0 - smoothstep(0.2, 0.5, fwidth(tier_y));
					float lip = (1.0 - smoothstep(0.0, 0.16, tf)) * t_aa * (1.0 - rope_k);
					c *= 1.0 - lip * 0.38;
					r_ao *= 1.0 - lip * 0.3;
					nb = normalize(nb - vec3(0.0, 1.0, 0.0) * smoothstep(0.86, 1.0, tf) * 0.35 * t_aa);
				}
				nb = normalize(nb + fr.t * sin(ph) * 0.42 * body);
				r_ao *= mix(1.0, mix(0.62, 1.0, crest), body);
				// 새끼줄: 짙은 볏짚 갈색에 꼰 결(비스듬한 줄)
				float tw = ang * 140.0 + lpos.y * 34.0;
				float tw_aa = 1.0 - smoothstep(0.25, 0.6, fwidth(tw));
				float tph = fract(tw) * 6.2831853;
				vec3 rope_c = c * vec3(0.52, 0.44, 0.33) * mix(1.0, mix(0.55, 1.15, 0.5 + 0.5 * cos(tph)), tw_aa);
				c = mix(c, rope_c, rope_k);
				nb = normalize(nb + fr.t * sin(tph) * 0.5 * rope_k * tw_aa);
				r_rough = mix(r_rough, 0.9, rope_k);
			}
			// 갯바위: 아래쪽 3할은 물이 드나들어 젖어 짙고 매끈함(해조가 덮음)
			if (rich_kind == 10) {
				float low = 1.0 - smoothstep(0.18, 0.4, hn + (tn.b - 0.5) * 0.15);
				c = mix(c, c * vec3(0.5, 0.5, 0.42), low * 0.8);
				r_rough = mix(r_rough, 0.3, low);
				r_spec = mix(0.45, 0.6, low);
			}
			// 냇돌: 물 높이 아래와 그 위 몇 cm 는 젖어 짙고 매끈함. 물 밖의 윗면에는 이끼(돌 층의 지의류 자리와 높이로 고름)
			if (rich_kind == 8) {
				float wy = wpos.y - wet_level;
				float wet = 1.0 - smoothstep(0.01, 0.06 + tn.b * 0.04, wy);
				float moss = smoothstep(0.55, 0.9, wn.y) * smoothstep(0.02, 0.1, wy) * smoothstep(0.45, 0.7, tn.b + (ta.g - 0.5) * 0.6);
				c = mix(c, c * vec3(0.62, 0.86, 0.42), moss * 0.55);
				c *= mix(1.0, 0.58, wet) * mix(1.0, 0.7, 1.0 - smoothstep(-0.03, 0.0, wy));
				r_rough = mix(r_rough, 0.22, wet);
				r_spec = mix(0.5, 0.62, wet);
				r_rough = mix(r_rough, 0.92, moss * 0.6);
			}
			// 숲 바위의 돌 면: 위를 보는 곳은 이끼가 번짐(돌 층의 높이와 지의류 자리로 고름)
			if (rich_kind == 11 && layer == L_STONE) {
				float moss = smoothstep(0.45, 0.85, wn.y) * smoothstep(0.4, 0.66, tn.b + (ta.g - 0.5) * 0.6);
				c = mix(c, c * vec3(0.6, 0.88, 0.42), moss * 0.6);
				r_rough = mix(r_rough, 0.92, moss * 0.6);
			}
			wnorm = normalize(m3 * nb);
		} else {
			wnorm = wn;
		}
		nm_xy = vec2(0.0);
	} else {
		c *= 1.0 + micro_g * grain_tint * 2.0 * (1.0 - is_snow_v * 0.65);
		// 접선 공간 근사로 월드 노멀 흔듦
		vec3 up_ref = abs(wn.y) < 0.92 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
		vec3 tang = normalize(cross(up_ref, wn));
		vec3 bitang = cross(wn, tang);
		wnorm = normalize(wn + tang * nm_xy.x + bitang * nm_xy.y);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);

	// 윗면에 살짝 앉은 겨울 서리(하얀 눈이 아닌 물건의 위쪽 면)
	if (frost_amt > 0.001) {
		float f_noise = texture(prop_nm, uv_b * 1.4).x;
		float up_mask = smoothstep(0.58, 0.94, wnorm.y + (f_noise - 0.5) * 0.22);
		vec3 frost_col = vec3(0.84, 0.87, 0.93);
		c = mix(c, frost_col, up_mask * frost_amt * (1.0 - is_snow_v));
	}

	// 밑동 차폐(AO) + 높이별 입체감(아래는 깊고 위는 햇빛 받음) + 풀 끝 밝기
	float base_ao = mix(1.0 - ao, 1.0, smoothstep(0.0, max(ao_len, 0.02), dy));
	float crown = mix(1.0 - crown_grad, 1.0 + crown_grad * 0.35, hn);
	c *= (0.45 + 0.55 * base_ao) * crown * (1.0 + tip * hn);

	// 눈 얹힌 정점은 조금 더 매끈하고 맑은 겨울 빛, 나머지는 물건별 거칠기
	// 겨울 나무(foliage_mode > 0.5)의 눈은 포슬한 무광으로, 바늘잎은 햇빛이 비쳐 들게 분리
	float snow_rough = mix(0.44, 0.82, foliage_mode);
	float snow_spec = mix(0.54, 0.24, foliage_mode);
	float r = mix(rough_val + micro_g * 0.14, snow_rough + micro_g * 0.08 * foliage_mode, is_snow_v);
	float sp = mix(spec_val, snow_spec, is_snow_v);

	if (r_rough >= 0.0) {
		r = mix(r, r_rough, 0.75);
	}
	if (r_spec >= 0.0) {
		sp = r_spec;
	}
	ALBEDO = c;
	ROUGHNESS = clamp(r, 0.08, 0.98);
	SPECULAR = sp;
	AO = mix(base_ao, 1.0, 0.15) * (r_rough >= 0.0 ? r_ao : mix(0.84, 1.0, nm_s.x));
	// 식생 역광 투과(갈대·풀·덤불·소나무 잎) 및 눈의 은은한 푸른 산란
	vec3 bl = mix(c * backlight_amt * 1.4, vec3(0.14, 0.18, 0.25), is_snow_v * 0.7);
	if (foliage_mode > 0.5) {
		float is_needle = smoothstep(0.01, 0.06, c.g - c.r) * (1.0 - is_snow_v);
		vec3 needle_bl = c * vec3(1.22, 1.32, 0.92) * backlight_amt * 2.1;
		vec3 twig_bl = c * backlight_amt * 0.55;
		vec3 snow_bl = vec3(0.18, 0.21, 0.28) * 0.85;
		bl = mix(mix(twig_bl, needle_bl, is_needle), snow_bl, is_snow_v);
	}
	BACKLIGHT = bl;
}
