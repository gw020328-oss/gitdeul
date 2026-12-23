extends RefCounted
## size_audit.gd 의 몸통(크기 재기). 혼자 돌리지 않음

static func _verts(n: Node, xf: Transform3D, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if sk == null:
				for p in v:
					out.append(mi.global_transform * p)
				continue
			var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / v.size()
			var mats: Array[Transform3D] = []
			for b in mi.skin.get_bind_count():
				var bi := mi.skin.get_bind_bone(b)
				if bi < 0:
					bi = sk.find_bone(mi.skin.get_bind_name(b))
				mats.append(sk.global_transform * sk.get_bone_global_pose(bi) * mi.skin.get_bind_pose(b))
			for i in v.size():
				var p := Vector3.ZERO
				for j in per:
					var ww := w[i * per + j]
					if ww > 0.0:
						p += (mats[bones[i * per + j]] * v[i]) * ww
				out.append(p)
	for c in n.get_children():
		_verts(c, xf, out)


## 노드의 방향에 맞춘 상자(옆으로 돌아 있어도 길이가 부풀지 않게)
static func _size(n: Node3D) -> AABB:
	var pts := []
	_verts(n, Transform3D.IDENTITY, pts)
	var inv := Transform3D(n.global_transform.basis.orthonormalized(), n.global_position).affine_inverse()
	var box := AABB()
	for i in pts.size():
		var q: Vector3 = inv * (pts[i] as Vector3)
		if i == 0:
			box = AABB(q, Vector3.ZERO)
		else:
			box = box.expand(q)
	return box


func run(tree: SceneTree) -> void:
	var root := tree.root
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await tree.process_frame
	var game: Node = root.get_node("Game")
	var bus: Node = root.get_node("Bus")
	game.store.disabled = true
	game.new_game("지킴이", "보호구역")
	game.state.tut.done = true
	game.sim.paused = true
	var av := WalkAvatar.new()
	root.add_child(av)
	await tree.process_frame
	var ab := _size(av)
	print("HERO\t%.3f\t눈높이 %.3f\t임시 모형 %s" % [ab.size.y, WalkCfg.current().eye, str(not WalkAvatar.keeper)])
	av.free()
	var actors: ActorsRoot = main.get_node("Actors")
	var world: Node = main.get_node("World")
	for z in game.content.zones:
		var zid: String = z.id
		game.state.z[zid].open = true
		game.sim.set_zone(zid)
		for i in 3:
			await tree.process_frame
		var Z: Dictionary = game.state.z[zid]
		for sp in z.species:
			game.state.clock = game.sim.phase_start(String(sp.dayPart[0])) + 5.0
			game.sim.reset_phase()
			Z.here.clear()
			if zid == "field":
				for k in ["-2,2", "-1,2", "-1,1", "-2,3"]:
					Z.tiles[k] = "water"  # 시작 땅에는 물 칸이 없어 물새가 설 못을 둠
			game.state.met[sp.id] = true
			game.state.rec[sp.id] = 2
			game.state.comfort[sp.id] = float(game.cfg.comfort.stay)
			var cell: Variant = game.sim.pick_cell(game.content.zone(zid), Z, game.content.sp[sp.id], Rng.new(7), {})
			Z.here[sp.id] = {"cell": str(cell)}
			actors.sync()
			await tree.process_frame
			var got: Array = actors.of_species(sp.id)
			if got.is_empty():
				print("NONE\t%s\t%s\t칸 %s" % [zid, sp.id, cell])
			for a: Actor in got.slice(0, 3):
				var b := _size(a.model)
				var land_y: float = world.height_at(a.p.x, a.p.y)
				print("ACTOR\t%s\t%s\t%d\t%.3f\t%.3f\t%.3f\t%.2f\t칸 %s=%s\t발 %.2f\t땅 %.2f" % [zid, sp.id, a.i, b.size.y, maxf(b.size.x, b.size.z), b.size.x, a.model_scale, cell, Z.tiles.get(str(cell), "?"), a.model.global_position.y + b.position.y, land_y])
		var sc: Scatter = world.scatter
		var bag := {}
		for ci in sc.terrain.cells.size():
			if sc.terrain.cell_in[ci] == 0:
				sc.terrain.zone.field_cell(sc, sc.terrain.cell_keys[ci], bag)
		sc.terrain.zone.extras(sc, bag)
		_props(sc, zid, "둘레", bag.values())
		_props(sc, zid, "판", sc.cell_items.values())


func _props(sc: Scatter, zid: String, where: String, lists: Array) -> void:
	var by := {}
	for l: Array in lists:
		for it: Array in l:
			var nm: String = it[0]
			if not sc.meshes.has(nm):
				continue
			var s: Vector3 = (it[1] as Transform3D).basis.get_scale()
			var m: Vector3 = (sc.meshes[nm] as Mesh).get_aabb().size
			if not by.has(nm):
				by[nm] = [[], []]
			by[nm][0].append(m.y * s.y)
			by[nm][1].append(maxf(m.x * s.x, m.z * s.z))
	var names := by.keys()
	names.sort()
	for nm in names:
		var h: Array = by[nm][0]
		var w: Array = by[nm][1]
		h.sort()
		w.sort()
		print("PROP\t%s\t%s\t%s\t%d\t%.2f\t%.2f\t%.2f\t%.2f" % [zid, where, nm, h.size(), h[0], h[h.size() / 2], h[-1], w[w.size() / 2]])
