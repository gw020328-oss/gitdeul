extends SceneTree
## 뽑은 묶음(pck)을 화면 없이 한 번 돌려 봄. ios.sh가 부름(묶음 밖의 파일이고 묶음에는 안 들어감).
##   godot --headless --main-pack gitdeul.pck --script /자리/tools/export/smoke.gd
## 묶음의 첫 장면을 300장면 돌리고, 장면을 지운 뒤 소리 스레드가 소리를 놓을 때까지 기다려 끝냄.
## 앞서 쓰던 --quit-after 300은 소리가 나는 채로 끝나서 "resources still in use at exit" 오류 줄이 가끔 났음(tests/run.gd의 _let_audio_go와 같은 까닭).
## 끝까지 돌면 SMOKE_OK 줄을 냄. ios.sh는 이 줄이 없으면 걸림으로 봄

const FRAMES := 300


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame   # 자동 로드(Game, Bus)가 먼저 들어오게
	var path := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if path == "" or change_scene_to_file(path) != OK:
		printerr("첫 장면을 못 엶: " + path)
		quit(1)
		return
	for i in FRAMES:
		await process_frame
	if current_scene == null:
		printerr("첫 장면이 없음: " + path)
		quit(1)
		return
	current_scene.queue_free()
	await process_frame
	await process_frame
	# 섞기를 한 번만 지나도 놓이지만 넉넉히 세 번. 소리 장치가 섞지 않으면 3초 뒤 그냥 끝냄
	var mixes := 0
	var last := AudioServer.get_time_since_last_mix()
	var until := Time.get_ticks_msec() + 3000
	while mixes < 3 and Time.get_ticks_msec() < until:
		OS.delay_msec(1)
		var now := AudioServer.get_time_since_last_mix()
		if now < last:
			mixes += 1
		last = now
	print("SMOKE_OK")
	quit(0)
