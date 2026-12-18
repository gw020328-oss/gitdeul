// 폰 단계(phone_low, phone_mid)의 땅 셰이더(GD-0 폰 단계 되돌리기). terrain.gdshader 와 같은 몸(terrain_body.gdshaderinc)에 PH_VERT_TINT 를 정함.
// 넓은 빛깔 변화(26m, 11m)와 얼룩(2~7m)은 꼭짓점(폰 보통 0.42m 간격)에서 셈하고, 가까운 잔결은 해시 잡음 대신 이미 읽은 땅 무늬 텍스처로 냄.
// 눈, 풀 깔개, 법선 요철, 반짝임은 판과 같이 화소마다 셈함. 걷는 화면의 폰 보통에서 한 장면이 0.1ms 쯤 줆(맥 M5). world.gd 가 폰 단계에서 terrain.gdshader 대신 끼움(재질과 값은 그대로)
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#define PH_VERT_TINT
#include "res://world/terrain_body.gdshaderinc"
