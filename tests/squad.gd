extends SceneTree
# Local Wrangler only. Run as --script tests/squad.gd -- <role> <shared run ID>.
# Roles: 0 host, 1 teammate, 2 enemy. Use a fresh ID and separate APPDATA for each client.
var g
var net
var role
var path

func _initialize():
	run.call_deferred()

func snap(label):
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/"+label+".png")

func key(code,pressed=true):
	var event=InputEventKey.new()
	event.pressed=pressed
	event.keycode=code
	g._input(event)

func run():
	assert(OS.get_environment("RED_MESA_LOCAL")=="1")
	var args=OS.get_cmdline_user_args()
	role=int(args[0])
	path="res://.tools/room-"+args[1]+".tmp"
	create_timer(100).timeout.connect(func(): quit(2))
	change_scene_to_file("res://range.tscn")
	await scene_changed
	g=current_scene
	# Script all controls, even when this graphical test is in the background.
	g.testing=true
	g.set_process_input(false)
	net=g.net
	var ui=net.menu
	var names=["KheGio","Mai","Nam"]
	ui.change_mode("guest")
	ui.player_name.text=names[role]
	ui.action.pressed.emit()
	while net.state.is_empty(): await process_frame
	if role==0:
		ui.custom(true)
		ui.secret.text="squad-test"
		ui.submit_room()
		while net.state.room=="": await process_frame
		var file=FileAccess.open(path,FileAccess.WRITE)
		file.store_string(net.state.room)
		file.close()
	else:
		while not FileAccess.file_exists(path): await process_frame
		ui.custom(false)
		ui.code.text=FileAccess.get_file_as_string(path)
		ui.secret.text="squad-test"
		ui.submit_room()
		while net.state.room=="": await process_frame
		if role==1: ui.choose_seat(1)
	while net.state.slots.count(null)!=27 or not net.state.slots[1]: await process_frame
	ui.chat_input.text=["Cả đội đáp ở Chợ Đồi nhé!","Mình đi cùng đội 01.","Đã sẵn sàng!"][role]
	ui.chat_input.text_submitted.emit(ui.chat_input.text)
	while ui.chat_rows.size()<3: await process_frame
	print("Room chat OK")
	if role==0:
		await snap("chat24")
		net.send({"op":"start"})
	while not g.online: await process_frame
	while g.flight.phase=="waiting" or g.flight.elapsed<5.2: await process_frame
	g.flight.jump()
	g.pause_game(true)
	while g.flight.phase!="ground":
		g.flight.auto_glide=true
		g.flight.glide_target=Vector3(-48+(role-1)*1.05,14,40)
		await process_frame
	g.yaw=0
	if g.paused: g.pause_game(false)
	while net.peers.values().any(func(p): return p.phase!="ground"): await process_frame
	await create_timer(0.6).timeout
	print("Landed ",g.body.position)
	var minimap=Rect2(0,0,188,188)
	var here=g.zone.map_pos(g.zone.player(),minimap)
	var dots=g.zone.teammate_markers(minimap,here)
	assert(dots.size()==(0 if role==2 else 1))
	if role!=2:
		assert(dots[0].color==g.zone.team_color(1-role))
		assert(dots[0].pos.distance_to(here)>=14)
	if role==2:
		for target in ["·KheGio","·Mai"]:
			var peer=net.peers.values().filter(func(p):return p.tag==target)[0]
			var seq=net.shot("melee",false)
			net.send({"op":"hit","target":peer.peer_id,"seq":seq,"zone":1})
			while not peer.down: await process_frame
			while peer.down: await process_frame
			await create_timer(0.5).timeout
	else:
		var mate=net.peers.values().filter(func(p):return p.friend)[0]
		for turn in 2:
			if role==turn:
				while not net.down: await process_frame
				assert(net.alive==3 and net.feed.is_empty())
				key(KEY_H)
				key(KEY_TAB)
				assert(g.task=="" and not g.gear.open)
				await create_timer(0.65).timeout
				assert(g.stance==2 and g.prone>0.9)
				assert(g.rig.wounded and not g.rig.gun.visible and not g.rig.viewgun.visible)
				await snap("down24")
				while net.down: await process_frame
				assert(g.hp==30 and net.alive==3)
				print("Revived at ",g.hp)
				if role==1: net.send({"op":"mark","at":[-48,40]})
			else:
				while not mate.down: await process_frame
				await create_timer(0.5).timeout
				assert(mate.rig.wounded and not mate.rig.gun.visible)
				key(KEY_F)
				await create_timer(0.9).timeout
				key(KEY_F,false)
				assert(mate.down)
				await create_timer(0.5).timeout
				key(KEY_F)
				while net.rescue_end==0: await process_frame
				await create_timer(2.0).timeout
				await snap("rescue24")
				while mate.down: await process_frame
				key(KEY_F,false)
				print("Held F, cancel and retry OK")
		if role==0:
			# Wait for the teammate to process the revive before ending the match.
			while not g.zone.pins.has(mate.peer_id): await process_frame
			var enemy=net.peers.values().filter(func(p):return not p.friend)[0]
			var seq=net.shot("melee",false)
			net.send({"op":"hit","target":enemy.peer_id,"seq":seq,"zone":1})
	while not net.won and net.result=="": await process_frame
	assert(net.feed.size()==1 and net.alive==2)
	print("Squad OK ",role)
	await create_timer(0.5).timeout
	quit()
