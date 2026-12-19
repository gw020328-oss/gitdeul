// 눈이 있는 구역(들녘)의 가꾸는 화면 둘레 땅 셰이더. tend_ring.gdshader 에 눈의 요철 무늬 한 장을 더함(GD-0 세 구역의 땅, 할 일 5).
// 폰 보통에서 둘레의 눈이 오려 붙인 흰 조각으로 보이던 것을 바람결 요철로 빛이 걸리게 함. 눈이 없는 구역은 tend_ring.gdshader 를 그대로 씀(world.gd 의 _ring_material)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#define TEND_LITE
#define TEND_LITE_SNOW
#include "res://world/terrain_body.gdshaderinc"
