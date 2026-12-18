// 가꾸는 화면(GD-0 넓은 땅 위의 가꿀 구역)에서 둘레의 땅 조각(Terrain.ring_chunks)과 들녘의 너른 들이 쓰는 가벼운 땅 셰이더.
// 가꾸는 화면은 화면 전체가 땅이라, 판과 같은 셰이더로 그리면 폰 보통에서 한 장면이 4할쯤 늘었음(12월 19일 잼). 빛깔의 셈은 terrain.gdshader 와 같고
// 잔결과 법선 요철, 눈의 반짝임만 뺌(TEND_LITE). 값은 world.gd 가 terrain.material 의 것을 그대로 옮겨 넣음(_sync_ring_material)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#define TEND_LITE
#include "res://world/terrain_body.gdshaderinc"
