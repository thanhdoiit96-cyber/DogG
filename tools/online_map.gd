extends SceneTree

# Rebuild server positions after changing the map or equipment.scatter offsets.
func _initialize():
	call_deferred("save_layout")

func save_layout():
	var world=preload("res://valley.gd").new()
	root.add_child(world)
	var points=[]
	for pos in world.caches:
		for offset in [Vector3.ZERO,Vector3(0.77,0,0.45),Vector3(-0.77,0,0.43),Vector3(0.76,0,-0.46),Vector3(-0.76,0,-0.46)]:
			points.append(coords(pos+offset))
	for pos in world.spawns:
		for dx in [-1.72,1.72]: points.append(coords(pos+Vector3(dx,-0.06,0)))
	var cover=[]
	for body in world.get_children():
		if not body is StaticBody3D or body.get_child_count()==0: continue
		var hit=body.get_child(0)
		if not hit is CollisionShape3D or not hit.shape is BoxShape3D: continue
		var half=hit.shape.size*0.5
		cover.append(coords(hit.global_position-half)+coords(hit.global_position+half))
	var file=FileAccess.open("res://server/layout.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"cover":cover,"points":points,"drops":world.drops.map(coords)})+"\n")
	# Centimetres on the same triangle grid used by Valley.floor_at().
	var samples=PackedInt32Array()
	for h in world.heights: samples.append(roundi(h*100))
	var terrain=FileAccess.open("res://server/terrain.json",FileAccess.WRITE)
	terrain.store_string(JSON.stringify({"edge":world.EDGE,"step":world.STEP,"cm":samples})+"\n")
	print(cover.size()," boxes, ",points.size()," items, ",world.drops.size()," landing sites")
	quit()

func coords(v):
	return [snappedf(v.x,0.01),snappedf(v.y,0.01),snappedf(v.z,0.01)]
