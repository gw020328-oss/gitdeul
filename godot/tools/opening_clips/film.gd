extends SceneTree
## 오프닝 넷째 컷의 영상(ui/opening/clips)을 만드는 고도 쪽(GD-46). 직접 부르지 않고 make.py 가 부름.
##   --job=shoot --clip=stream --dir=폴더 [--every=N] [--숫자=값...]   게임을 돌리며 프레임을 폴더에 png 로 둠(대본은 reel.gd)
##   --job=pack --dir=폴더                                       그 png 를 차례로 띄움. 고도의 영상 쓰기(--write-movie 나올.ogv)와 함께 써서 ogv 로 묶음

const DT := 1.0 / 30.0


func _initialize() -> void:
	var args := ShotKit.parse_args(OS.get_cmdline_user_args())
	ShotKit.setup_run(args)
	if args.get("job", "") == "pack":
		await _pack(str(args.get("dir", "")))
		return
	await process_frame
	var old: Variant = ShotKit.use_temp_settings(self)
	# 대본은 자동 로드가 뜬 뒤에 읽음(게임의 이름을 바로 씀)
	var scr := load("res://tools/opening_clips/reel.gd") as GDScript
	var code := 1
	if scr != null and scr.can_instantiate():
		var reel: Object = scr.new()
		await reel.shoot(self, args)
		code = 0 if reel.sent > 0 else 1
		print("CLIP frames=%d" % reel.sent)
	ShotKit.restore_settings(self, old)
	ShotKit.finish(self, code)


## 첫 그림은 창이 뜨기 전에 놓아 두어 영상의 맨 앞이 검지 않게 함
func _pack(dir: String) -> void:
	var files := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".png"))
	files.sort()
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(r)
	for f in files:
		r.texture = ImageTexture.create_from_image(Image.load_from_file(dir.path_join(f)))
		r.size = root.get_visible_rect().size
		RenderingServer.force_draw(false, DT)
		await process_frame
	print("PACK frames=%d size=%s" % [files.size(), root.size])
	ShotKit.finish(self, 0 if files.size() > 0 else 1)
