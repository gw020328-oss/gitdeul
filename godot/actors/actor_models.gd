class_name ActorModels
extends RefCounted
## 이웃 모형(assets/animals/, G5)을 불러 두는 곳. 모형 하나는 한 번만 불러 PackedScene 을 쥠.
## 약속(assets/animals/README.md): 1 단위 = 1 m, 발밑이 원점, 앞이 +Z, 루트 아래 AnimationPlayer 에 idle, feed, alert, move, rest, (fly) 토막.
## 키와 길이는 노드 model 의 메타 extras(gd_height, gd_length).

const DIR := "res://assets/animals/"

static var _cache := {}


## 모형 파일 자리. meshy 면 그림에서 만든 모형(ActorCfg.MESHY_LOOK 쪽), 아니면 간단한 모형.
## 풀은 자란 정도(plant_stage 1~3)마다 파일이 따로(<id>_s1.glb)
static func path_for(sp_id: String, meshy: bool, plant_stage: int = 0) -> String:
	if plant_stage > 0:
		return "%s%s_s%d.glb" % [DIR, sp_id, plant_stage]
	if meshy and sp_id in ActorCfg.MESHY_RIG:
		return "%s%s_meshy_color.glb" % [DIR, sp_id]  # 이 종들은 빛깔 덩이판만 있음
	if meshy:
		return "%s%s_meshy_%s.glb" % [DIR, sp_id, ActorCfg.MESHY_LOOK]
	return "%s%s.glb" % [DIR, sp_id]


## {scene: PackedScene, height: float, length: float, fly: bool, clips: PackedStringArray}. 파일이 없으면 빈 사전
static func info(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var out := {}
	if ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var inst: Node = scene.instantiate()
			var m := inst.get_node_or_null("model")
			var ex: Dictionary = m.get_meta("extras", {}) if m != null else {}
			var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			var clips := ap.get_animation_list() if ap != null else PackedStringArray()
			out = {
				"scene": scene,
				"height": float(ex.get("gd_height", 1.0)),
				"length": float(ex.get("gd_length", 1.0)),
				"fly": clips.has("fly"),
				"clips": clips,
			}
			inst.free()
	_cache[path] = out
	return out


## 이 종은 날 수 있는가: 간단한 모형에 fly 토막이 있음
static func can_fly(sp_id: String) -> bool:
	return bool(info(path_for(sp_id, false)).get("fly", false))


static func has_meshy(sp_id: String) -> bool:
	return (ActorCfg.MESHY_H.has(sp_id) or sp_id in ActorCfg.MESHY_RIG) and not info(path_for(sp_id, true)).is_empty()


## 간단한 모형의 뼈대에 묶은 Meshy 모형이 있는가
static func has_rig(sp_id: String) -> bool:
	return sp_id in ActorCfg.MESHY_RIG and has_meshy(sp_id)


static func clear_cache() -> void:
	_cache.clear()
