extends SceneTree
## 수첩 종이의 결 그림(paper_1.png, paper_2.png)을 굽는 도구(GD-46). 창 없이 돌림:
##   godot --headless --path godot --script res://ui/theme/paper_make.gd


func _init() -> void:
	for k in [1, 2]:
		var p := UiPaper.DIR + "paper_%d.png" % k
		var err := UiPaper.make(k).save_png(ProjectSettings.globalize_path(p))
		print(p, " ", err)
	quit()
