// 촘촘한 질감(GD-0 rich, 12월 20일). 코드로 구운 재질 그림 묶음(assets/textures/rich, tools/bake_tex/rich_tex.py)을
// 물건의 겉에 입힘. 물건(glb)에는 UV 가 없어서, 면마다 그 면의 방향으로 그림을 펴서 붙임(면 펴기).
// 면의 방향은 화소의 이웃 차이(dFdx, dFdy)로 얻은 참 면 법선이라 둥근 법선의 물건에서도 결이 미끄러지지 않음.
// 볏짚처럼 둥근 것은 물건의 세로축을 감아 붙임(원통 펴기).
// 층 차례는 rich_tex.py 의 LAYERS 와 같음

const float L_ROOF = 0.0;
const float L_WOOD = 1.0;
const float L_PLASTER = 2.0;
const float L_STRAW = 3.0;
const float L_STONE = 4.0;
const float L_BARK = 5.0;
const float L_SNOW = 6.0;
const float L_SOIL = 7.0;
const float L_NEEDLE = 8.0;

uniform sampler2DArray rich_alb : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rich_nrm : filter_linear_mipmap_anisotropic, repeat_enable;

struct RichFrame {
	vec3 n;   // 면 법선(물건 공간)
	vec3 t;   // 가로(물건 공간)
	vec3 b;   // 위로(물건 공간)
};

// 면 법선과 그 면의 가로, 위 방향(물건 공간). ref 는 둥근 법선(방향을 맞춤)
RichFrame rich_frame(vec3 lp, vec3 ref) {
	vec3 ng = normalize(cross(dFdy(lp), dFdx(lp)));
	if (dot(ng, ref) < 0.0) {
		ng = -ng;
	}
	RichFrame f;
	f.n = ng;
	vec3 up = abs(ng.y) < 0.985 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	f.t = normalize(cross(up, ng));
	f.b = cross(ng, f.t);
	return f;
}

vec2 rich_uv(vec3 lp, RichFrame f) {
	return vec2(dot(lp, f.t), dot(lp, f.b));
}

// 원통 펴기: 세로축을 감음. k 는 한 바퀴에 그림 몇 장(정수라야 이음매가 없음)
vec2 rich_uv_cyl(vec3 lp, float k, float v_len) {
	float a = atan(lp.z, lp.x) / 6.2831853 + 0.5;
	return vec2(a * k, lp.y / v_len);
}

// 접선 공간 법선 n_t(-1~1)를 물건 공간 틀에 얹어 둥근 법선 base 를 휨
vec3 rich_bend(vec3 base, RichFrame f, vec2 n_t, float k) {
	return normalize(base + (f.t * n_t.x + f.b * n_t.y) * k);
}
