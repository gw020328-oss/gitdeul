class_name PhotoAlbum
extends RefCounted
## 사진첩의 자료와 사진 그림(G10, 웹 판 photo.js 의 alb, 그림 저장, 표지, 오늘의 후보). 노드 없이 돎. 모두 static.
##
## 다른 세션(집의 사진 벽 G13, 도감 표지 G11)은 여기서만 읽음. 읽는 길은 photo/README.md 의 "사진을 읽는 길".
##
## 기록(rec)은 게임 저장 Game.state.photo 에 들어가고 웹 판과 꼴이 같음. 그림은 따로 user://photos/<id>.webp(설계 9장).
##   Game.state.photo = {lens: ["base"], use: "base", n: 0, alb: {종: {"0"~"3": rec}}, today: {y, d, list: [rec]}}
##   rec = {id: "p12", st: 별 0~3, q: 견줄 점수, sc: 장면 칸 0~3, y: 해, d: 날, ph: 때 id, lens: 렌즈 id}
##   칸 sc: 1~3 은 그 종의 들름, 머묾, 깃듦의 장면, 0 은 장면이 없는 사진("그 밖")
## 열쇠가 문자열인 것은 저장을 JSON 으로 쓰고 읽어도 그대로이게 하려는 것임

const SLOTS := [1, 2, 3]

## 사진 그림을 두는 자리(시험은 따로 둠)
static var dir := "user://photos"
## 시험과 그림 찍기가 쓰는 임시 자리: 프로세스 번호를 붙여 같은 때에 도는 다른 사본과 밟지 않게 함(user:// 는 사본끼리 함께 씀)
static func use_scratch_dir(tag: String) -> void:
	dir = "user://%s_%d" % [tag, OS.get_process_id()]


## 임시 자리의 그림을 모두 지우고 원래 자리로 돌아감
static func reset_dir() -> void:
	if dir != "user://photos":   # 진짜 사진 자리는 건드리지 않음
		var d := DirAccess.open(dir)
		if d != null:
			for f in d.get_files():
				d.remove(f)
		DirAccess.remove_absolute(dir)
	dir = "user://photos"
	forget()


## 그림이 메모리에 있는 것(저장에 실패해도 이 창에서는 보이게)
static var _imgs: Dictionary = {}
static var _tex: Dictionary = {}
static var _full := false


# ---------------------------------------------------------------- 기록

## 게임 저장의 photo 칸. 없으면 채움
static func p() -> Dictionary:
	var s: Dictionary = Game.state
	var ph: Variant = s.get("photo")
	if not (ph is Dictionary) or not (ph as Dictionary).has("alb"):
		s["photo"] = {"lens": ["base"], "use": "base", "n": 0, "alb": {}}
	return s["photo"]


static func _k(slot: int) -> String:
	return str(slot)


## 종 하나의 칸들: {"0"~"3": rec}. 없으면 빈 사전(저장에 넣지 않음)
static func slots_of(sp_id: String) -> Dictionary:
	return (p().alb as Dictionary).get(sp_id, {})


## 칸 하나의 기록. 없으면 {}
static func at(sp_id: String, slot: int) -> Dictionary:
	return slots_of(sp_id).get(_k(slot), {})


## 새 기록이 옛 기록보다 나은가: 별이 많거나, 같으면 점수가 높음
static func better(n: Dictionary, o: Dictionary) -> bool:
	return o.is_empty() or int(n.st) > int(o.st) or (int(n.st) == int(o.st) and float(n.q) > float(o.q))


## 도감 표지: 그 종의 모든 칸 가운데 가장 좋은 한 장. 없으면 {}
static func cover(sp_id: String) -> Dictionary:
	var best: Dictionary = {}
	var al := slots_of(sp_id)
	for k in al:
		if better(al[k], best):
			best = al[k]
	return best


## 사진첩의 모든 사진(종 순서, 칸 순서). 각 기록에 sp 를 더해 돌려줌
static func records(sp_id: String = "") -> Array:
	var out: Array = []
	var ids: Array = [sp_id] if sp_id != "" else _species_order()
	for id in ids:
		var al := slots_of(id)
		for slot in [0, 1, 2, 3]:
			if al.has(_k(slot)):
				var r: Dictionary = (al[_k(slot)] as Dictionary).duplicate()
				r["sp"] = id
				out.append(r)
	return out


static func _species_order() -> Array:
	var out: Array = []
	if Game.content != null:
		for sp in Game.content.allsp:
			out.append(String(sp.id))
	for id in (p().alb as Dictionary):
		if not out.has(id):
			out.append(id)
	return out


## 찍은 장면의 수(장면 칸 1~3 만. "그 밖"은 세지 않음. 웹 판 PH.count)
static func count() -> int:
	var n := 0
	var alb: Dictionary = p().alb
	for sp in alb:
		for slot in SLOTS:
			if alb[sp].has(_k(slot)):
				n += 1
	return n


## 채울 수 있는 장면의 수: 이 판에 든 이웃 x 3(웹 판 PH.total)
static func total() -> int:
	return Game.visible_species().size() * 3


## 가진 사진 전부의 id(그림을 지우지 않을 것들): 사진첩, 오늘의 후보, 집의 벽
static func used_ids() -> Dictionary:
	var used := {}
	var alb: Dictionary = p().alb
	for sp in alb:
		for k in alb[sp]:
			used[alb[sp][k].id] = true
	for r in _today_list():
		used[r.id] = true
	var house: Variant = Game.state.get("house")
	if house is Dictionary:
		for r in (house as Dictionary).get("wall", []):
			if r is Dictionary and (r as Dictionary).has("id"):
				used[r.id] = true
	return used


# ---------------------------------------------------------------- 오늘의 후보(집의 벽에 걸 것)

static func _today_list() -> Array:
	var t: Variant = p().get("today")
	var s: Dictionary = Game.state
	if t is Dictionary and int((t as Dictionary).get("y", -1)) == int(s.year) and int((t as Dictionary).get("d", -1)) == int(s.day):
		return (t as Dictionary).get("list", [])
	return []


## 오늘 찍은 사진 가운데 별이 하나라도 붙은 것(별이 많은 순). 그림이 있는 것만. 집의 벽이 걸 후보(웹 판 PH.today).
## 사진첩에 못 든 사진도 들어 있음. 어제 것은 아침이 오면 사라짐(벽에 걸었으면 그림이 남음)
static func today() -> Array:
	var out: Array = []
	for r: Dictionary in _today_list():
		if has_image(String(r.id)):
			# 집의 벽(G13)은 장면 칸을 글로 받음: "1"~"3", 장면이 없으면 "". 사진첩 안의 기록은 정수 그대로
			var c: Dictionary = r.duplicate()
			c["sc"] = str(int(r.sc)) if int(r.get("sc", 0)) > 0 else ""
			out.append(c)
	return out


static func _keep_today(res: Dictionary, kept: Dictionary, img: Image) -> void:
	var ph := p()
	var s: Dictionary = Game.state
	var t: Variant = ph.get("today")
	if not (t is Dictionary) or int((t as Dictionary).get("y", -1)) != int(s.year) or int((t as Dictionary).get("d", -1)) != int(s.day):
		ph["today"] = {"y": int(s.year), "d": int(s.day), "list": []}
	var list: Array = ph.today.list
	var rec: Dictionary
	if not kept.is_empty():
		rec = kept.rec
	else:
		ph["n"] = int(ph.n) + 1
		rec = _make_rec("p" + str(int(ph.n)), res)
		_store_image(String(rec.id), img)
	# 사진첩 기록과 같은 사진이면 같은 id(그림도 하나). 칸 기록이 바뀌어도 오늘의 후보는 자기 사본을 가짐
	var copy := rec.duplicate()
	copy["sp"] = String(res.sp)
	list.append(copy)
	Num.stable_sort(list, func(a: Dictionary, b: Dictionary) -> int:
		if int(a.st) != int(b.st):
			return int(b.st) - int(a.st)
		return int(signf(float(b.q) - float(a.q))))
	while list.size() > PhotoCfg.today_max():
		list.pop_back()


# ---------------------------------------------------------------- 찍은 것을 넣음

static func _make_rec(id: String, res: Dictionary) -> Dictionary:
	var scene: Variant = res.get("scene")
	var sc := int((scene as Dictionary).stage) if scene is Dictionary else 0
	var s: Dictionary = Game.state
	return {
		"id": id, "st": int(res.st), "q": snappedf(float(res.q), 0.001), "sc": sc,
		"y": int(s.year), "d": int(s.day), "ph": String(Game.sim.phase().id), "lens": PhotoLens.cur_id(),
	}


## 사진첩에 넣음(웹 판 keep). res 는 PhotoJudge 의 답, img 는 저장할 사진 그림.
## 같은 칸이면 별이 많거나 점수가 높은 것이 남음. 장면 없는 사진은 그 종의 모든 장면 사진보다 나을 때만 남음.
## 남겼으면 {slot, first, cover, rec}(first: 그 종의 첫 사진, cover: 표지가 바뀜), 못 남겼으면 {}
static func keep(res: Dictionary, img: Image) -> Dictionary:
	var ph := p()
	var sp_id := String(res.sp)
	var alb: Dictionary = ph.alb
	if not alb.has(sp_id):
		alb[sp_id] = {}
	var al: Dictionary = alb[sp_id]
	var scene: Variant = res.get("scene")
	var slot := int((scene as Dictionary).stage) if scene is Dictionary else 0
	var cover_before := cover(sp_id)
	ph["n"] = int(ph.n) + 1
	var rec := _make_rec("p" + str(int(ph.n)), res)
	var out: Dictionary = {}
	var ok_keep := better(rec, al.get(_k(slot), {}))
	# 장면 없는 사진은 모든 장면 사진보다 나을 때만 남긴다(그때는 그것이 표지다)
	if ok_keep and slot == 0:
		for k in SLOTS:
			if al.has(_k(k)) and not better(rec, al[_k(k)]):
				ok_keep = false
	if ok_keep:
		al[_k(slot)] = rec
		_store_image(String(rec.id), img)
		if slot != 0 and al.has("0") and not better(al["0"], rec):
			al.erase("0")
		var cov := cover(sp_id)
		out = {"slot": slot, "first": cover_before.is_empty(), "cover": cov.get("id", "") == rec.id and not cover_before.is_empty(), "rec": rec}
	if alb[sp_id].is_empty():
		alb.erase(sp_id)
	if res.st > 0:
		_keep_today(res, out, img)
	purge()
	_save()
	return out


static func _save() -> void:
	if Game.store != null:
		Game.store.save()


# ---------------------------------------------------------------- 그림

static func path_of(id: String) -> String:
	return dir + "/" + id + ".webp"


static func has_image(id: String) -> bool:
	return _imgs.has(id) or FileAccess.file_exists(path_of(id))


## 사진 그림(Image). 메모리에 있으면 그것, 아니면 파일. 없으면 null
static func image(id: String) -> Image:
	if _imgs.has(id):
		return _imgs[id]
	var path := path_of(id)
	if not FileAccess.file_exists(path):
		return null
	var im := Image.load_from_file(path)
	if im != null and not im.is_empty():
		_imgs[id] = im
		return im
	return null


## 사진 그림을 화면에 놓을 꼴로(TextureRect.texture, 3D 재질의 albedo_texture). 없으면 null
static func texture(id: String) -> Texture2D:
	if _tex.has(id):
		return _tex[id]
	var im := image(id)
	if im == null:
		return null
	var t := ImageTexture.create_from_image(im)
	_tex[id] = t
	return t


static func _store_image(id: String, img: Image) -> void:
	_imgs[id] = img
	_tex.erase(id)
	if img == null or img.is_empty():
		return
	var ok := false
	if DirAccess.make_dir_recursive_absolute(dir) == OK or DirAccess.dir_exists_absolute(dir):
		ok = img.save_webp(path_of(id), true, PhotoCfg.quality()) == OK
	if ok:
		_full = false
	else:
		_tell_full()


static func _tell_full() -> void:
	if not _full:
		Bus.toast.emit("사진을 저장할 자리가 모자라요", "게임은 그대로 저장돼요. 새 사진은 창을 닫으면 사라져요.", 0)
	_full = true


## 쓰지 않는 그림 파일과 메모리를 지움(사진첩, 오늘의 후보, 집의 벽에 없는 것)
static func purge() -> void:
	var used := used_ids()
	for id in _imgs.keys():
		if not used.has(id):
			_imgs.erase(id)
			_tex.erase(id)
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".webp") and not used.has(f.get_basename()):
			d.remove(f)


## 메모리에 둔 그림을 비움(판을 새로 읽거나 시험이 끝날 때). 파일은 그대로
static func forget() -> void:
	_imgs.clear()
	_tex.clear()
	_full = false
