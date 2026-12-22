extends SceneTree
# Local Worker only, using a random temporary username and password.
func _initialize():
	run.call_deferred()

func wait_for(check):
	for i in 360:
		if check.call(): return true
		await process_frame
	return false

func run():
	if not OS.has_feature("editor") or OS.get_environment("RED_MESA_LOCAL")!="1":
		quit(5)
		return
	change_scene_to_file("res://range.tscn")
	await scene_changed
	var net=current_scene.net
	var menu=net.menu
	var name="Pilot"+Crypto.new().generate_random_bytes(4).hex_encode()
	var passphrase=Crypto.new().generate_random_bytes(15).hex_encode()
	for step in ["register","bad","login"]:
		menu.change_mode("register" if step=="register" else "login")
		menu.player_name.text=name
		menu.secret.text=passphrase+"x" if step=="bad" else passphrase
		menu.action.pressed.emit()
		if step=="bad":
			if not await wait_for(func(): return menu.message.text.begins_with("Sai tên")):
				push_error("Invalid login response")
				quit(2)
				return
			continue
		if not await wait_for(func(): return not net.state.is_empty()):
			push_error("No account lobby")
			quit(3)
			return
		assert(net.state.profile.name==name and net.state.profile.xp==0 and net.password=="")
		menu.leave()
		await create_timer(0.25).timeout
	print("Godot account registration, sign out, rejected password, login OK")
	quit()
