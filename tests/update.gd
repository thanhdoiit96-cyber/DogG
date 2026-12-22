extends SceneTree

# Run with an isolated APPDATA so published game data is never changed.
func _initialize():
	call_deferred("run")

func run():
	var u=root.get_node("Updates")
	if not OS.has_feature("editor") or OS.get_environment("RED_MESA_UPDATE_TEST")!=OS.get_user_data_dir().replace("\\","/"):
		push_error("Set RED_MESA_UPDATE_TEST to the isolated user directory.")
		quit(1)
		return
	assert(u.load_key())
	u.enabled=true
	var target=u.read_build()
	u.build=target-1
	if "--live" in OS.get_cmdline_user_args():
		var menu
		if DisplayServer.get_name()!="headless":
			var game=load("res://range.tscn").instantiate()
			root.add_child(game)
			menu=game.net.menu
			await process_frame
		else: u.check()
		if u.request:
			u.request.request_completed.connect(func(result,code,_headers,_body): print("HTTP result ",result," code ",code))
		while u.state=="checking": await process_frame
		print("Online check ",u.state," ",u.detail)
		if u.state!="available":
			quit(2)
			return
		if menu:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.tools/update-menu.png")
			menu.update_button.pressed.emit()
		else: u.download()
		if u.request:
			u.request.request_completed.connect(func(result,code,_headers,body): print("PCK result ",result," code ",code," bytes ",body.size()))
		while u.state=="downloading": await process_frame
		print("Online download ",u.state," ",u.detail)
		if menu:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.tools/update-ready.png")
		if u.state!="ready":
			quit(3)
			return
	else:
		u.manifest=FileAccess.get_file_as_string("res://build/updates/latest.json")
		var data=u.verify(u.manifest)
		if data.is_empty():
			push_error("Signature validation failed")
			quit(4)
			return
		assert(u.verify(u.manifest.replace("windows-g47-1","windows-g47-2")).is_empty())
		var bytes=FileAccess.get_file_as_bytes("res://build/updates/"+data.sha256+".pck")
		assert(not u.stage(bytes.slice(0,bytes.size()-1)))
		bytes[0]^=1
		assert(not u.stage(bytes))
		bytes[0]^=1
		assert(u.stage(bytes))
		u.build=data.build
		assert(not u.stage(bytes))
		u.build=target-1
		print("Invalid manifest, partial, modified and same-version updates rejected")
	var pending=u.validated_file(u.NEXT)
	print("Staged ",pending)
	quit(0 if pending.get("build")==target else 5)
