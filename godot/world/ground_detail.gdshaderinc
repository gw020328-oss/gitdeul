// 땅의 잔결(그래픽 올리기 8). 사진 결이 아니라 붓으로 문지른 듯한 은은한 빛깔 얼룩과 결.
// - 얼룩: 2~6m 크기의 밝고 어두운 곳과 빛깔(누르스름함과 푸르스름함)이 조금씩 다름
// - 결: 0.3~0.8m 크기의 부드러운 결. 화소 하나가 덮는 땅이 넓어지면(멀리, 비스듬히) 저절로 옅어져 반짝이지 않음
// 잡음은 sin 없는 해시로 셈(폰에서 가벼움). 값은 지을 때 terrain.gd 와 구역이 넣음

uniform float detail = 1.0;   // 얼룩과 결의 세기(구역마다). 0 이면 끔
uniform float grain = 1.0;    // 잔결(폰 낮음 0)

float gd_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float gd_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(gd_hash(i), gd_hash(i + vec2(1, 0)), f.x), mix(gd_hash(i + vec2(0, 1)), gd_hash(i + vec2(1, 1)), f.x), f.y);
}

// 얼룩 몫만(결 없음)의 곱. 꼭짓점에서도 쓸 수 있음(가꾸는 화면 둘레의 가벼운 땅, GD-0). ground_detail 의 얼룩과 같은 셈
vec3 ground_blotch(vec2 p) {
	if (detail <= 0.0) {
		return vec3(1.0);
	}
	vec2 q = vec2(p.x * 0.8 + p.y * 0.35, p.y * 0.9 - p.x * 0.3);
	float m = gd_noise(q / 5.5) * 0.6 + gd_noise(q / 2.2 + 17.0) * 0.4;
	float hue = gd_noise(p / 7.0 + 41.0);
	return vec3(1.0 + (m - 0.5) * 0.2 * detail) * mix(vec3(1.0, 1.0, 1.0), mix(vec3(0.97, 0.99, 1.04), vec3(1.04, 1.01, 0.93), hue), detail);
}

// c: 선형 바탕빛, p: 월드 xz(미터). 얼룩과 결을 입힌 빛을 돌려줌
vec3 ground_detail(vec3 c, vec2 p) {
	if (detail <= 0.0) {
		return c;
	}
	// 얼룩: 비스듬히 늘인 두 겹(둥근 반점이 아니라 문지른 자국처럼)
	vec2 q = vec2(p.x * 0.8 + p.y * 0.35, p.y * 0.9 - p.x * 0.3);
	float m = gd_noise(q / 5.5) * 0.6 + gd_noise(q / 2.2 + 17.0) * 0.4;
	float hue = gd_noise(p / 7.0 + 41.0);
	c *= 1.0 + (m - 0.5) * 0.2 * detail;
	c *= mix(vec3(1.0, 1.0, 1.0), mix(vec3(0.97, 0.99, 1.04), vec3(1.04, 1.01, 0.93), hue), detail);
	// 결: 가까운 곳만. 화소의 땅 폭(fwidth)이 결 크기의 반을 넘으면 사라짐
	float fw = length(fwidth(p));
	float near_k = grain * (1.0 - smoothstep(0.08, 0.22, fw));
	if (near_k > 0.001) {
		vec2 g = vec2(p.x * 1.0 + p.y * 0.5, p.y * 1.2 - p.x * 0.25);
		float s = gd_noise(g / 0.75) * 0.6 + gd_noise(g / 0.32 + 5.0) * 0.4;
		c *= 1.0 + (s - 0.5) * 0.13 * detail * near_k;
	}
	return c;
}
