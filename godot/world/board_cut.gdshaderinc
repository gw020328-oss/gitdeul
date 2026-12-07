// 가꾸는 화면에서 판(가운데에서 cut_rings 겹까지의 육각 칸) 밖을 잘라 낼 때 씀. WorldHex.at 와 같은 셈
// xz_m 은 월드 자리(미터), unit 은 땅 단위(Terrain.U, 2.7m)
bool board_cut_inside(vec2 xz_m, float unit, float rings) {
	float x = xz_m.x / unit;
	float z = xz_m.y / unit;
	float R = 0.62;
	float qf = (1.7320508 / 3.0 * x - z / 3.0) / R;
	float rf = (2.0 / 3.0 * z) / R;
	float sf = -qf - rf;
	float q = round(qf);
	float r = round(rf);
	float s = round(sf);
	float dq = abs(q - qf);
	float dr = abs(r - rf);
	float ds = abs(s - sf);
	if (dq > dr && dq > ds) {
		q = -r - s;
	} else if (dr > ds) {
		r = -q - s;
	}
	return (abs(q) + abs(r) + abs(q + r)) * 0.5 <= rings + 0.01;
}
