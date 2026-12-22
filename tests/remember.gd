extends SceneTree
const Store=preload("res://login_store.gd")

func _initialize():
	run.call_deferred()

func run():
	if not OS.has_feature("editor") or OS.get_environment("RED_MESA_LOCAL")!="1" or not OS.get_user_data_dir().replace("\\","/").contains("/.tools/"):
		quit(2)
		return
	var mode=OS.get_cmdline_user_args()[0]
	create_timer(18).timeout.connect(func(): quit(3))
	if mode=="first": Store.clear()
	change_scene_to_file("res://range.tscn")
	await scene_changed
	var net=current_scene.net
	var menu=net.menu
	if mode=="first" or mode=="private":
		menu.change_mode("register")
		menu.player_name.text="Pilot"+Crypto.new().generate_random_bytes(4).hex_encode()
		menu.secret.text=Crypto.new().generate_random_bytes(15).hex_encode()
		net.remember_login=mode=="first"
		menu.action.pressed.emit()
	while net.state.is_empty(): await process_frame
	assert(net.state.profile.name.begins_with("Pilot"))
	if mode=="private":
		assert(not FileAccess.file_exists(Store.path()))
		print("Saving disabled OK")
	elif mode=="first":
		assert(not net.save_failed)
		var saved=Store.read()
		assert(saved[0]==net.state.profile.name)
		assert(not FileAccess.get_file_as_bytes(Store.path()).hex_encode().contains(saved[1].to_utf8_buffer().hex_encode()))
		print("Protected session written")
	else:
		assert(net.login_mode=="restore")
		print("Restored on fresh launch")
		var saved=Store.read()
		menu.leave()
		await create_timer(0.5).timeout
		assert(not FileAccess.file_exists(Store.path()))
		net.connect_player(saved[0],"restore",saved[1])
		while net.socket: await process_frame
		assert(net.state.is_empty() and menu.message.text.contains("hết hạn"))
		print("Local sign-out and server revocation OK")
	quit()
