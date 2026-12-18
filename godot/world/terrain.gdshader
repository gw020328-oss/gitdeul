// 실사적인 겨울 땅 (판과 둘레의 들).
// - PBR(diffuse_burley, specular_schlick_ggx) 기반: 흙덩이·논고랑·바퀴 자국 파임·젖은 진흙 윤기·바람결 눈(사스트루기)·눈 결정 반짝임
// - 모든 미세 결은 밉맵이 있는 절차적 텍스처(WorldTex)에서 읽어 멀리서 지글거리지 않고 모바일에서 가벼움
// - UV.x 는 길의 세기(0~1), UV.y 는 칸의 눈 치우침(-9 이면 눈이 없는 곳). 눈 잡음은 CPU 해시 표(hash_lut)와 일치
// - 꼭짓점 빛깔의 알파는 풀이 땅을 덮는 정도(들녘이 칸마다 줌). thatch 가 0 이면 쓰지 않음(숲, 냇가는 예전 그대로)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// 몸은 terrain_body.gdshaderinc(가꾸는 화면 둘레의 가벼운 판 tend_ring.gdshader 와 함께 씀)
#include "res://world/terrain_body.gdshaderinc"
