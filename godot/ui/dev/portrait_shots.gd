extends RefCounted
## 이웃의 얼굴 그림(UiPortrait) 서른여섯 종을 도감의 칸 크기로 한 장에 모아 찍음(GD-46). tools/shots/sets.json 의 portraits 묶음이 부름.
## 찍기 전에 idle 몸짓의 여러 때에서 그림마다 네 가장자리에 닿은 화소를 세어 그림 폴더의 가장자리_<배치>.txt에 적음(top, bottom, left, right 는 닿은 화소 수).
## 화면 없이 도는 시험은 화소가 없어서 같은 일을 꼭짓점으로 봄(tests/test_ui_portrait_frame.gd)
## args: layout("phone", "pc")

const TIMES := 8


func shot_setup(main: Node, scene: Dictionary) -> void:
	var tree := main.get_tree()
	UiLayout.override_kind = str(scene.get("args", {}).get("layout", "pc"))
	var m := UiLayout.metrics()
	var phone := UiLayout.is_phone()
	var side := float(m.btn) * (2.4 if phone else 3.2)  # 도감의 그림 칸(dex.gd _picture)
	var layer := CanvasLayer.new()
	layer.layer = 100
	main.add_child(layer)
	var bg := ColorRect.new()
	bg.color = NotebookTheme.C.paper
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.theme = NotebookTheme.build(m)
	layer.add_child(bg)
	var grid := GridContainer.new()
	grid.columns = 9 if phone else 10
	grid.position = Vector2(8, 8)
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 0)
	bg.add_child(grid)
	var pics := {}
	for sp in Game.content.sp:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		var f := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = NotebookTheme.C.paper_2
		sb.border_color = NotebookTheme.C.line
		sb.set_border_width_all(1)
		f.add_theme_stylebox_override("panel", sb)
		f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pics[sp] = UiPortrait.make(sp, side)
		f.add_child(pics[sp])
		v.add_child(f)
		var nm := Label.new()
		nm.text = str(Game.content.sp[sp].name)
		nm.add_theme_font_size_override("font_size", 20)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(nm)
		grid.add_child(v)
	await tree.process_frame
	await tree.process_frame
	var hit := {}
	for i in TIMES:
		for sp in pics:
			_seek(pics[sp], float(i) / TIMES)
		await tree.process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		for sp in pics:
			var e := edges((pics[sp].get_node("View") as SubViewport).get_texture().get_image())
			var o: Array = hit.get(sp, [0, 0, 0, 0])
			hit[sp] = [maxi(o[0], e[0]), maxi(o[1], e[1]), maxi(o[2], e[2]), maxi(o[3], e[3])]
	var lines := PackedStringArray()
	var n := 0
	for sp in hit:
		var h: Array = hit[sp]
		var bad: bool = h.max() > 0
		n += int(bad)
		if bad:
			lines.append("%s %s top=%d bottom=%d left=%d right=%d" % [sp, Game.content.sp[sp].name, h[0], h[1], h[2], h[3]])
	lines.append("닿은 종 %d / %d" % [n, hit.size()])
	var dir := str(ShotKit.parse_args(OS.get_cmdline_user_args()).get("out", ""))
	if dir != "":
		var out := FileAccess.open(dir.path_join("가장자리_%s.txt" % m.kind), FileAccess.WRITE)
		if out != null:
			out.store_string("\n".join(lines) + "\n")
	for sp in pics:
		_seek(pics[sp], 0.0)
	UiLayout.override_kind = ""


func _seek(p: UiPortrait, k: float) -> void:
	var ap := p.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null or not ap.has_animation("idle"):
		return
	ap.play("idle")
	ap.seek(ap.get_animation("idle").length * k, true)
	ap.pause()


## 그림의 네 가장자리 줄에 닿은 몸의 화소 수 [위, 아래, 왼쪽, 오른쪽]
static func edges(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var out := [0, 0, 0, 0]
	for x in w:
		out[0] += int(img.get_pixel(x, 0).a > 0.05)
		out[1] += int(img.get_pixel(x, h - 1).a > 0.05)
	for y in h:
		out[2] += int(img.get_pixel(0, y).a > 0.05)
		out[3] += int(img.get_pixel(w - 1, y).a > 0.05)
	return out
