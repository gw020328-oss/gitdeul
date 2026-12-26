class_name PhotoLens
extends RefCounted
## 사진기의 렌즈(G10, 웹 판 photo.js 의 PH.lens, has, cur, use, cycle, buy). 노드 없이 돎. 모두 static.
## 가진 렌즈와 끼운 렌즈는 게임 저장 Game.state.photo 의 lens(배열), use(id)에 있음. 돈은 렌즈를 살 때만 나감.

const TELE_ZOOM := 2.0  ## 이 배율 이상이면 망원(쌍안경처럼 멀리 있는 이웃을 바라볼 수 있음. 웹 판 walk.js)


static func has(id: String) -> bool:
	return (PhotoAlbum.p().lens as Array).has(id)


## 끼운 렌즈의 정의 {id, name, zoom, cost}. 가지지 않은 것이 끼워져 있으면 기본 렌즈
static func cur() -> Dictionary:
	var use := String(PhotoAlbum.p().get("use", "base"))
	return PhotoCfg.lens(use if has(use) else "base")


static func cur_id() -> String:
	return String(cur().id)


## 끼운 렌즈의 세로 시야(도)
static func fov() -> float:
	return PhotoCfg.fov_of(cur())


## 가진 렌즈들(배율이 작은 것부터. 장면표의 차례)
static func owned() -> Array:
	return PhotoCfg.lenses().filter(func(l: Dictionary) -> bool: return has(String(l.id)))


static func is_tele() -> bool:
	return float(cur().zoom) >= TELE_ZOOM


static func use(id: String) -> bool:
	if not has(id):
		return false
	PhotoAlbum.p()["use"] = id
	PhotoAlbum._save()
	Bus.lens.emit(id)
	return true


## 가진 렌즈 가운데 다음(dir 1)이나 앞(dir -1)으로
static func cycle(dir: int) -> void:
	var o := owned()
	if o.size() < 2:
		return
	var i := o.find(cur())
	use(String(o[posmod(i + dir, o.size())].id))


## 렌즈를 삼. {ok, msg?, sub?}
static func buy(id: String) -> Dictionary:
	var l := PhotoCfg.lens(id)
	if String(l.id) != id or has(id):
		return {"ok": false}
	var cost := float(l.cost)
	if float(Game.state.money) < cost:
		return {"ok": false, "msg": "돈이 모자라요", "sub": Text.josa(String(l.name), "은/는") + " " + Text.josa(Num.js_str(cost), "이에요/예요") + "."}
	Game.state["money"] = float(Game.state.money) - cost
	(PhotoAlbum.p().lens as Array).append(id)
	PhotoAlbum.p()["use"] = id
	if Game.store != null:
		Game.store.save_now()
	Bus.lens.emit(id)
	Bus.ui.emit()
	return {"ok": true, "msg": Text.josa(String(l.name), "을/를") + " 샀어요 · 돈 -" + Num.js_str(cost), "sub": "더 멀리서도 크게 담겨요."}
