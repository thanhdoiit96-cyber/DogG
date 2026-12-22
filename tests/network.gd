extends Node
# Run two editor clients (--network-test, second with --guest). Private room only.
var g
var net

func press(code):
	var key=InputEventKey.new()
	key.keycode=code
	key.pressed=true
	g._input(key)

func snap(label):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.tools/"+label+".png")

func delay(seconds):
	await get_tree().create_timer(seconds).timeout

func click_seat(menu,index):
	await delay(0.15)
	var side=index/3
	var at=menu.room_panel.global_position+Vector2(17+345*(side/5)+102,47+(side%5)*112+27+(index%3)*27+12)
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		ev.position=at
		get_viewport().push_input(ev,true)
		await delay(0.04)
	while net.state.slots[index]==null: await delay(0.03)
	assert(net.state.slots[index].id==net.state.id)
	print("Clicked seat ",index+1)

func run(game):
	g=game
	net=g.net
	get_tree().create_timer(80).timeout.connect(func():
		push_error("Timeout in private match test")
		get_tree().quit(1))
	var guest="--guest" in OS.get_cmdline_user_args()
	var lobby=net.menu
	await delay(0.5)
	if Engine.has_meta("test_team"):
		assert(net.state.team==Engine.get_meta("test_team"))
		assert(net.socket and g.in_menu)
		g.options.history(net.nickname)
		await delay(0.3)
		await snap("history")
		print("Same team after match: ",net.state.team)
		get_tree().quit(0)
		return
	g.options.settings()
	await delay(0.2)
	await snap("settings")
	g.options.close()
	lobby.change_mode("guest")
	lobby.player_name.text="Guest" if guest else "Host"
	lobby.action.pressed.emit()
	while net.state.is_empty(): await delay(0.1)
	Engine.set_meta("test_team",net.state.team)
	var path="res://.tools/network-room.tmp"
	if guest:
		while not FileAccess.file_exists(path): await delay(0.1)
		lobby.custom(false)
		while lobby.rooms.is_empty(): await delay(0.05)
		lobby.code.text=FileAccess.get_file_as_string(path)
		lobby.secret.text="local-match"
		lobby.submit_room()
		while net.state.room=="": await delay(0.05)
		await click_seat(lobby,29)
		await delay(0.4)
		await click_seat(lobby,3)
	else:
		lobby.custom(true)
		lobby.secret.text="local-match"
		lobby.submit_room()
		while net.state.room=="": await delay(0.1)
		var file=FileAccess.open(path,FileAccess.WRITE)
		file.store_string(net.state.room)
		file.close()
		while net.state.slots[29]==null: await delay(0.05)
		while net.state.slots[3]==null: await delay(0.05)
		await delay(0.4)
		net.send({"op":"start"})
	while not g.online or net.peers.is_empty(): await delay(0.1)
	assert(g.slot==5 and g.gear.guns==["","",""] and g.gear.used()==0)
	assert(g.gear.ground.size()==710 and net.alive==2 and net.custom and g.zone.radius==340)
	var peer=net.peers.values()[0]
	while not peer.received: await delay(0.1)
	print("Warmup with ",peer.tag," seed=",g.match_seed)
	while g.flight.phase=="waiting": await delay(0.05)
	if not guest:
		var token=net.token
		net.socket.close()
		while not net.reconnecting: await delay(0.05)
		while net.reconnecting: await delay(0.05)
		assert(token==net.token and net.result=="")
		print("Reconnected in flight")
	while g.flight.elapsed<5.0: await delay(0.02)
	press(KEY_SPACE)
	while g.flight.phase!="ground" or peer.phase!="ground": await delay(0.1)
	print("Landed ",g.body.position," peer ",peer.position)
	await delay(0.6)
	if not guest:
		var gap=g.body.position.distance_to(peer.position)
		if gap>3.8:
			push_error("Test jumpers landed too far apart: "+str(gap))
			get_tree().quit(2)
			return
		var seq=net.shot("melee",false)
		net.send({"op":"hit","target":peer.peer_id,"seq":seq,"zone":1})
		while net.victory_left<=0: await delay(0.1)
		assert(net.kills==1 and net.damage==100 and net.feed.size()==1 and net.alive==1 and net.xp==0)
		assert(g.gear.crates.size()==1)
		await delay(0.25)
		await snap("victory")
		press(KEY_ENTER)
	while net.result=="": await delay(0.1)
	print("Live result ",net.result," hp=",g.hp)
	assert(net.result==("THẤT BẠI" if guest else "CHIẾN THẮNG"))
	await delay(0.35)
	await snap("end-loss" if guest else "end-win")
	press(KEY_ENTER)
