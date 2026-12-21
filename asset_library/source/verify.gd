extends SceneTree

func _init():
	var root = ProjectSettings.globalize_path(get_script().resource_path).get_base_dir().get_base_dir() + "/"
	var records = JSON.parse_string(FileAccess.get_file_as_string(root+"catalog.json"))
	var total = 0
	for item in records:
		var file = root + item.file
		var doc = GLTFDocument.new()
		var state = GLTFState.new()
		state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
		if FileAccess.get_sha256(file) != item.sha256 or doc.append_from_file(file,state) != OK:
			print("FAIL ",file)
			continue
		var scene = doc.generate_scene(state)
		if not scene:
			print("FAIL scene ",file)
			continue
		var count = 0
		for m in scene.find_children("*","MeshInstance3D",true,false):
			if m.mesh and m.mesh.get_surface_count()>0:
				count += 1
		if scene is MeshInstance3D and scene.mesh:
			count += 1
		if count > 0:
			total += 1
		else:
			print("FAIL mesh ",file)
		scene.free()
	print("Loaded ",total," / ",records.size())
	quit(0 if total == records.size() and total>0 else 1)

