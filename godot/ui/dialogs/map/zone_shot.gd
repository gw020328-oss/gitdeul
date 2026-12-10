class_name ZoneShot
extends RefCounted
## 구역 전경 사진(GD-46, 규원 "꾸민 결과물이 한 눈에"). 지도 카드가 그 구역의 실제 모습을 보이게, 가꾸는 화면의 3D 전경을 작은 그림으로 찍어 둠.
## 언제: 지도를 열 때와 하루 결산을 열 때, 가꾸는 화면에 있을 때만. 지금 있는 구역 하나만 찍음(다른 구역은 지난번 그림).
## 어떻게: 같은 3D 세상(World3D)을 보는 작은 SubViewport에 가꾸는 카메라를 옮겨 한 번만 그림. 화면의 UI는 들어가지 않고, 큰 화면은 그대로임.
## 어디: user://zone_shots/<구역>.webp (SIZE 정사각, 손실 압축). 게임 저장(save.json)의 꼴은 바꾸지 않음. 파일이 없거나 못 읽어도 카드는 납작한 판 그림을 씀.
## 화면 없이 도는 실행(시험, --headless)에서는 찍지 않음.

const DIR := "user://zone_shots"
const SIZE := 512
## 구역 id -> Texture2D(이번 실행에서 찍었거나 읽은 것)
static var cache := {}
## 찍는 중(겹쳐 찍지 않게)
static var busy := false


static func path(zid: String) -> String:
	return DIR + "/" + zid + ".webp"


## 그 구역의 전경 그림. 없으면 null
static func texture(zid: String) -> Texture2D:
	if cache.has(zid):
		return cache[zid]
	var p := path(zid)
	if not FileAccess.file_exists(p):
		return null
	var img := Image.load_from_file(p)
	if img == null or img.is_empty():
		return null
	var t := ImageTexture.create_from_image(img)
	cache[zid] = t
	return t


## 찍을 수 있는 때인가: 화면이 있고, 가꾸는 화면이고, 카메라가 있음
static func can_shoot(host: Node) -> bool:
	if busy or host == null or not host.is_inside_tree():
		return false
	if DisplayServer.get_name() == "headless":
		return false
	if Game.mode != Game.MODE_TEND:
		return false
	return host.get_viewport().get_camera_3d() != null


## 지금 구역을 찍어 저장하고 cache에 둠. 끝나면 done(구역 id)를 부름. 찍을 때가 아니면 아무것도 안 함
static func shoot(host: Node, zid: String, done: Callable = Callable()) -> void:
	if not can_shoot(host):
		return
	busy = true
	var main_vp := host.get_viewport()
	var src := main_vp.get_camera_3d()
	var vp := SubViewport.new()
	vp.name = "ZoneShotViewport"
	vp.size = Vector2i(SIZE, SIZE)
	vp.world_3d = main_vp.find_world_3d()
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.projection = src.projection
	# 정사각 그림에 판 전체가 들어오게 시야를 조금 넓힘(가꾸는 화면은 가로로 넓어 양옆이 더 보이므로)
	cam.fov = minf(src.fov * 1.3, 100.0)
	cam.size = src.size * 1.3
	cam.near = src.near
	cam.far = src.far
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.environment = src.environment
	cam.attributes = src.attributes
	cam.cull_mask = src.cull_mask
	vp.add_child(cam)
	host.add_child(vp)
	cam.global_transform = src.global_transform
	cam.current = true
	# 몇 장면을 그린 뒤에 가져옴(한 장면만으로는 그림자와 빛이 덜 잡히거나 빈 그림이 나왔음)
	for i in 4:
		await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image() if is_instance_valid(vp) else null
	if is_instance_valid(vp):
		vp.queue_free()
	busy = false
	if img == null or img.is_empty() or _blank(img):
		return
	cache[zid] = ImageTexture.create_from_image(img)
	DirAccess.make_dir_recursive_absolute(DIR)
	img.save_webp(path(zid), true, 0.8)
	if done.is_valid():
		done.call(zid)


## 처음과 지금을 같은 자리, 같은 낮빛으로 찍음(한 해의 변화). boards의 판마다 그림 하나. 파일로 남기지 않음.
## 화면의 땅은 건드리지 않음: 제 3D 세상을 가진 작은 SubViewport 안에 땅을 따로 지어 찍고 지움(그래서 걷는 화면과 방 안에서도 찍힘).
const PAIR := Vector2i(800, 400)
## 가꾸는 카메라의 거리에 곱함(판이 그림에 꽉 차게)
const PAIR_NEAR := 0.76
const PAIR_TIME := 0.36
## 지난번에 판들을 짓는 데 걸린 ms(재는 데 씀)
static var pair_ms := 0.0


## 그림들(판과 같은 차례)을 돌려줌. 찍을 수 없으면 빈 것
static func shoot_boards(host: Node, zid: String, boards: Array) -> Array:
	if busy or host == null or not host.is_inside_tree() or DisplayServer.get_name() == "headless":
		return []
	busy = true
	pair_ms = 0.0
	var views: Array[SubViewport] = []
	var far_r := 0.0
	for b in boards:
		var vp := SubViewport.new()
		vp.name = "BoardShotViewport"
		vp.size = PAIR
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_2X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var w := _build_board(host, vp, zid, b)
		far_r = maxf(far_r, w.zone_radius())
		views.append(vp)
	# 넓힌 땅이 커 보이게, 두 그림 모두 넓은 쪽에 맞춘 한 거리에서 찍음
	for vp in views:
		var cam := Camera3D.new()
		cam.fov = TendMode.CAM_FOV
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.far = 600.0
		vp.add_child(cam)
		var el := TendMode.CAM_EL
		var az := TendMode.CAM_AZ
		var target := Vector3(0, TendMode.CAM_LOOK_Y, 0)
		cam.position = target + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * TendMode.CAM_K * far_r * PAIR_NEAR
		cam.look_at(target)
		cam.current = true
	for i in 4:
		await RenderingServer.frame_post_draw
	var out := []
	for vp in views:
		if is_instance_valid(vp):
			var img := vp.get_texture().get_image()
			if img != null and not img.is_empty() and not _blank(img):
				out.append(ImageTexture.create_from_image(img))
			vp.queue_free()
	busy = false
	return out if out.size() == boards.size() else []


## vp 안에 판 b로 땅을 지음. 땅은 Game.state에서 판을 읽으므로 짓는 동안만 바꿔 끼우고 곧바로 되돌림(짓기는 한 번에 끝남)
static func _build_board(host: Node, vp: SubViewport, zid: String, b: Dictionary) -> WorldRoot:
	var Z: Dictionary = Game.state.z[zid]
	var keep_zone = Game.state.zone
	var w := WorldRoot.new()
	w.follow_clock = false
	w.time_of_day = PAIR_TIME
	w.mode = "tend"
	vp.add_child(w)
	# 다 지었다는 알림(Bus.built)은 화면의 땅 몫이라 이 동안 막음
	Bus.set_block_signals(true)
	Game.state.zone = zid
	Game.state.z[zid] = Z.merged(b, true)
	host.add_child(vp)
	w.set_mode("tend")
	w.set_time(PAIR_TIME)
	Game.state.z[zid] = Z
	Game.state.zone = keep_zone
	Bus.set_block_signals(false)
	pair_ms += w.built_ms
	return w


## 한 빛깔뿐인 그림(아직 안 그려진 것)인가: 몇 점을 견줌
static func _blank(img: Image) -> bool:
	var c0 := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
	for p in [Vector2i(img.get_width() / 3, img.get_height() / 2), Vector2i(img.get_width() / 2, img.get_height() * 2 / 3), Vector2i(img.get_width() * 2 / 3, img.get_height() / 3)]:
		var c := img.get_pixelv(p)
		if absf(c.r - c0.r) + absf(c.g - c0.g) + absf(c.b - c0.b) > 0.02:
			return false
	return true
