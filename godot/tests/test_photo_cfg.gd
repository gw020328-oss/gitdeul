extends TestCase
## 관찰 사진의 숫자와 장면표(G10): 웹 판 config.js 의 photo 그대로. 렌즈의 시야는 걷는 화면의 52도에서.

func test_웹_판_숫자가_그대로() -> bool:
	near(PhotoCfg.frame_h(), 0.76, 1e-9, "틀의 높이 0.76")
	near(PhotoCfg.fill_lo(), 0.3, 1e-9, "거리 별 아래")
	near(PhotoCfg.fill_hi(), 0.95, 1e-9, "거리 별 위")
	near(PhotoCfg.edge(), 0.015, 1e-9, "구도 별의 가장자리")
	near(PhotoCfg.back(), -0.5, 1e-9, "뒷모습")
	near(PhotoCfg.cool(), 0.6, 1e-9, "다음 사진까지")
	near(PhotoCfg.walk_speed(), 0.5, 1e-9, "사진기를 든 동안 걷는 빠르기")
	eq(PhotoCfg.thumb(), Vector2i(432, 288), "저장하는 사진은 웹 판(216x144)의 두 배")
	eq(PhotoCfg.big(), Vector2i(768, 512), "결과 카드 사진은 웹 판(384x256)의 두 배")
	near(PhotoCfg.quality(), 0.62, 1e-9, "저장 품질")
	eq(PhotoCfg.today_max(), 6, "집의 벽 후보 수")
	return true


func test_렌즈_셋의_배율과_값() -> bool:
	var ls := PhotoCfg.lenses()
	eq(ls.size(), 3, "렌즈 셋")
	eq(String(ls[0].id), "base", "기본 렌즈")
	near(float(ls[0].zoom), 1.0, 1e-9, "기본 1배")
	near(float(ls[0].cost), 0.0, 1e-9, "기본은 거저")
	near(float(ls[1].zoom), 2.2, 1e-9, "망원 2.2배")
	near(float(ls[1].cost), 40.0, 1e-9, "망원 40")
	near(float(ls[2].zoom), 4.0, 1e-9, "큰 망원 4배")
	near(float(ls[2].cost), 100.0, 1e-9, "큰 망원 100")
	near(PhotoCfg.fov_of(ls[0]), 52.0, 1e-9, "기본 시야 52도")
	near(PhotoCfg.fov_of(ls[1]), 25.0, 0.1, "망원 25도(웹 판 README)")
	near(PhotoCfg.fov_of(ls[2]), 14.0, 0.5, "큰 망원 14도 남짓")
	return true


func test_장면표_일곱_종() -> bool:
	Game.new_game("", "")
	var want := {
		"crane": ["번갈아 살피기", "가족", "춤"],
		"stork": ["홀로 살피기", "걸으며 사냥", "무리"],
		"swan": ["떠서 살피기", "물속에 고개 묻기", "가족"],
		"kestrel": ["앉아 살피기", "낮게 날기", "내리꽂기"],
		"beangoose": ["고개 들기", "쉬기", "큰 무리"],
		"wfgoose": ["고개 들기", "쉬기", "큰 무리"],
		"mallard": ["고개 들기", "함께 떠 있기", "물에서 쉬기"],
	}
	for sp in want:
		var sc := PhotoScenes.of(sp)
		eq(sc.size(), 3, sp + " 장면 셋")
		for i in 3:
			eq(String(sc[i].name), String(want[sp][i]), "%s %d단계 장면 이름" % [sp, i + 1])
			eq(int(sc[i].stage), i + 1, "%s 단계 번호" % sp)
	eq(int(PhotoScenes.of("crane")[1].n), 3, "두루미 가족은 셋")
	eq(int(PhotoScenes.of("wfgoose")[2].n), 5, "쇠기러기 큰 무리는 다섯")
	eq(PhotoScenes.name_of("crane", 0), "그 밖", "장면 없는 사진")
	return true


func test_장면표에_없는_종은_움직임의_갈래로() -> bool:
	Game.new_game("", "")
	# 걷는 새: 고개 들기, 느긋하게 걷기. 표에는 있어서 직접 갈래로 정한 종을 고름(원앙은 물에 뜨는 새)
	var f := PhotoScenes.of("mandarin")
	eq(String(f[0].t), "scan", "물에 뜨는 새 들름은 살피기")
	eq(String(f[1].t), "feed", "물에 뜨는 새 머묾은 먹이 찾기")
	eq(String(f[1].name), "먹이 찾기", "이름")
	eq(String(f[2].t), "group", "깃듦은 무리")
	var fish := PhotoScenes.of("pirami")
	eq(String(fish[0].name), "헤엄", "물고기 들름")
	eq(String(fish[2].name), "큰 떼", "물고기 깃듦")
	var plant := PhotoScenes.of(String(Game.content.allsp.filter(func(s): return s.kind == "plant")[0].id))
	eq(String(plant[0].name), "싹", "풀은 싹, 자람, 군락")
	eq(int(plant[2].k), 3, "군락은 셋째")
	return true
