// 물 셰이더 셋(들녘과 숲의 water.gdshader, 바닷가의 tide_water.gdshader, 냇가의 brook_water.gdshader)이 함께 쓰는 몫.
// 12월 7일 그래픽 올리기(GD-46): 물은 실제처럼 살아 움직이게. 물건과 땅의 꼴(둥글고 두툼함)은 그대로.
// - 물결: 코드로 만든 물결 무늬(WaterTex.normal_map(), 이음매 없는 128x128)를 두 크기로 서로 다른 쪽으로 흘려 겹침
// - 비침: 반사 방향의 하늘빛을 셰이더에서 셈(지평선 빛에서 꼭대기 빛으로). 장면을 한 번 더 그리지 않고,
//   화면 뒤 그림과 깊이 그림도 읽지 않음. 그래서 Mobile 과 Compatibility 에서 같고 폰에서 가벼움.
//   땅의 바닥 빛과 그늘은 그대로(환경의 하늘 비침은 끈 채로 둠. world.gd)
// - 해 반짝임: 반사 방향이 해 쪽에 가까울수록 밝음. 물결이 흔들리면 반짝임이 낮은 해 아래로 길게 퍼져 길이 됨
// - 하늘빛과 해는 world.gd 의 set_time 이 "water_surface" 무리의 재질에 넣음(때마다 바뀜)
// 빛 셈(light())은 쓰지 않고 비침과 반짝임은 EMISSION 으로 더함(폰에서 정점 셰이딩을 켜도 그대로 나오게).

uniform sampler2D wave_nm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 sky_top : source_color = vec3(0.66, 0.74, 0.85);
uniform vec3 sky_hor : source_color = vec3(0.95, 0.85, 0.75);
uniform vec3 sun_dir = vec3(-0.8, 0.4, 0.3);              // 해(밤에는 달)가 있는 쪽, 월드
uniform vec3 sun_col : source_color = vec3(1.0, 0.9, 0.8);
uniform float sun_amt = 2.0;                              // 반짝임의 세기(햇빛 세기를 따름)
uniform float water_detail = 1.0;                         // 0 이면 가벼운 길(폰 낮음): 물결 한 겹, 물결선 없음

// 물결 무늬 한 겹: 접선 공간의 노멀(xy 기울기)
vec2 wave_tilt(vec2 uv) {
	return texture(wave_nm, uv).xy * 2.0 - 1.0;
}

// 월드의 물 노멀. xz 는 미터, scale 은 물결 한 장의 크기(미터), flow 는 흐르는 쪽과 빠르기(미터/초), amp 는 기울기의 세기
vec3 water_normal(vec2 xz, float scale, vec2 flow, float amp, float t) {
	vec2 a = wave_tilt(xz / scale + flow * t / scale);
	vec2 g = a;
	if (water_detail > 0.5) {
		// 둘째 겹: 조금 작고 비스듬히 다른 쪽으로. 두 겹이 엇갈려 무늬가 되풀이로 안 보임
		vec2 f2 = vec2(-flow.y, flow.x) * 0.6 + flow * 0.5;
		vec2 b = wave_tilt(xz / (scale * 0.43) + vec2(0.37, 0.71) - f2 * t / (scale * 0.43));
		g = a * 0.6 + b * 0.55;
	}
	return normalize(vec3(g.x * amp, 1.0, g.y * amp));
}

// 반사 방향 r 쪽의 하늘빛(sky.gdshader 와 같은 빛깔: 지평선에서 꼭대기로). 물결에 흔들려도 얼룩지지 않게 하늘보다 느리게 바뀜
vec3 water_sky(vec3 r) {
	float e = max(r.y, 0.0);
	return mix(sky_hor, sky_top, smoothstep(0.0, 0.75, e) * 0.85);
}

// 멀수록 물결을 눌러 줌(먼 물이 잘게 반짝이며 지글거리지 않게). 가까운 5m 안은 그대로
float water_far_calm(vec3 wpos, vec3 cam) {
	return 1.0 / (1.0 + max(length(cam - wpos) - 5.0, 0.0) * 0.06);
}

// 해 반짝임: 좁고 센 점과 넓고 옅은 번짐
vec3 water_glint(vec3 r, float sharp) {
	float s = max(dot(r, normalize(sun_dir)), 0.0);
	float up = smoothstep(-0.02, 0.06, sun_dir.y);
	return sun_col * sun_amt * up * (pow(s, 900.0 * sharp) * 6.0 + pow(s, 60.0 * sharp) * 0.22);
}

// 비스듬히 볼수록 많이 비침(슐릭 근사에 바닥값을 조금 올림. 위에서 보면 물속 빛, 낮게 보면 하늘)
float water_fresnel(vec3 n, vec3 v, float floor_amt) {
	float c = clamp(dot(n, v), 0.0, 1.0);
	return floor_amt + (1.0 - floor_amt) * pow(1.0 - c, 4.0);
}

vec3 world_to_view_normal(mat4 view_matrix, vec3 n) {
	return normalize((view_matrix * vec4(n, 0.0)).xyz);
}
