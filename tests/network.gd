extends Node

var g
var net

# A third connection keeps the match alive after Guest dies and observes
# the recovered weapon's first shot before leaving the private test room.
var observer
var observer_ping=0.0
var guest_out=false
var observer_joined=false

func _process(dt):
	if not observer: return
	observer.poll()
	if observer.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	observer_ping-=dt
	if observer_ping<=0:
		observer_ping=8
		observer.send_text(JSON.stringify({"op":"ping"}))
	while observer.get_available_packet_count()>0:
		var d=JSON.parse_string(observer.get_packet().get_string_from_utf8())
		if d.op=="lobby" and not observer_joined:
			observer_joined=true
			observer.send_text(JSON.stringify({"op":"join","code":net.state.team}))
		if d.op=="out" and d.id==net.state.id: guest_out=true
		if guest_out and d.op=="shot" and d.weapon in g.Weapons.AIRDROP:
			print("Third client saw recovered weapon fire: ",d.weapon)
			observer.close()
			return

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

func run(game):
	g=game
	net=g.net
	get_tree().create_timer(85).timeout.connect(func():
		push_error("Timeout in live match test")
		get_tree().quit(1))
	var args=OS.get_cmdline_user_args()
	var guest="--guest" in args
	var lobby=net.menu
	await delay(0.6)
	await snap("menu")
	lobby.player_name.text="Guest" if guest else "Host"
	lobby.action.pressed.emit()
	while net.state.is_empty():
		await get_tree().physics_frame
		if not net.socket:
			push_error(lobby.message.text)
			get_tree().quit(2)
			return
	print("Connected")
	await snap("team")
	var path="res://.tools/network-room.tmp"
	if guest:
		observer=WebSocketPeer.new()
		observer.connect_to_url(net.ENDPOINT)
		while observer.get_ready_state()!=WebSocketPeer.STATE_OPEN: await delay(0.05)
		observer.send_text(JSON.stringify({"op":"hello","name":"Observer"}))
		while net.state.members.size()<2: await delay(0.05)
		while not FileAccess.file_exists(path): await delay(0.1)
		lobby.code.text=FileAccess.get_file_as_string(path)
		lobby.submit("enter")
	else:
		net.send({"op":"create"})
		while net.state.room=="": await delay(0.1)
		var f=FileAccess.open(path,FileAccess.WRITE)
		f.store_string(net.state.room)
		f.close()
		while net.state.rivals.is_empty(): await delay(0.1)
		await snap("custom")
		net.send({"op":"start"})
	while not g.online or net.peers.is_empty(): await delay(0.1)
	assert(g.slot==5 and g.gear.guns==["","",""] and g.gear.used()==0 and g.gear.limit_space()==4)
	var peer=net.peers.values().filter(func(p): return p.tag!="Observer")[0]
	while not peer.received: await delay(0.1)
	print("Visible ",peer.tag," seed=",g.match_seed," pos=",peer.position," zone=",g.zone.radius)
	var start=Time.get_ticks_msec()
	await delay(1)
	await snap("waiting")
	if not guest:
		g.zone.expanded=true
		var ev=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.position=g.zone.map_rect().get_center()+Vector2(50,-50)
		ev.pressed=true
		g._input(ev)
		await delay(1)
		assert(g.zone.pins.size()==1)
		await snap("waypoint")
		g.zone.expanded=false
	await delay(1)
	assert(g.flight.phase=="waiting" and g.gear.nearby().is_empty())
	while g.flight.phase=="waiting": await delay(0.05)
	print("Boarded after ",Time.get_ticks_msec()-start," ms")
	if guest: assert(g.zone.pins.is_empty())
	await delay(3)
	await snap("aircraft")
	if not guest:
		await delay(2)
		var key=InputEventKey.new()
		key.keycode=KEY_SPACE
		key.pressed=true
		g._input(key)
	while g.flight.phase=="plane": await delay(0.1)
	await delay(2)
	await snap("chute")
	while g.flight.phase!="ground" or peer.phase!="ground": await delay(0.1)
	print("Landed ",g.body.position)
	await delay(0.5)
	if not guest:
		g.body.position=g.world.spawns[0]
		await delay(0.3)
		g.gear.pickup_one("loot_1")
		while not g.gear.equipped(0): await delay(0.05)
		print("Got ",g.gear.guns[0])
	else:
		while g.gear.ground.has("loot_1"): await delay(0.05)
		print("Pickup replicated")
	# Fast-forward the same flight in each client and contend for one shared crate.
	var drop=g.gear.drop
	drop.launch()
	drop.update(13.1)
	g.body.position=drop.landing+Vector3.BACK*1.8
	g.gear.toggle()
	await delay(0.7)
	await snap("airdrop")
	if guest:
		g.gear.pickup_one("air_0_rifle")
		while not g.gear.equipped(0): await delay(0.05)
		print("Supply rifle ",g.gear.guns[0])
		g.gear.pickup_one("air_0_heavy")
		while not g.gear.armor.has("head"): await delay(0.05)
		g.gear.pickup_one("air_0_titan")
		while not g.gear.armor.has("body"): await delay(0.05)
		g.gear.life.heavy=57
		g.gear.life.titan=130
		g.hp=10
		g.ammo[0]=3
		g.reserve[5]=17
		g.gear.pickup_one("air_0_6x")
		while not g.gear.bag.has("6x"): await delay(0.05)
		g.gear.use_item("6x")
	else:
		while "air_0_rifle" in drop.stock: await delay(0.05)
		while peer.kit.armor.get("head")!="heavy": await delay(0.05)
		print("Supply rifle and helmet replicated")
	g.gear.toggle()
	g.body.position=g.world.at(-48,65 if not guest else 55)+Vector3.UP*0.06
	g.yaw=PI if guest else 0.0
	g.pitch=-0.03
	g.pause_game(false)
	await delay(1.5)
	if not guest:
		g.aiming=true
		await delay(0.6)
		await snap("opponent")
		for i in 8:
			if net.result!="" or not is_instance_valid(peer) or not g.gear.crates.is_empty(): break
			g.range_point=peer.position+Vector3.UP*1.08
			g.fire()
			await delay(0.32)
	if not guest:
		while g.gear.crates.is_empty(): await delay(0.1)
		assert(net.victory_left==0 and net.result=="")
		assert(g.gear.crates.size()==1)
		var box=g.gear.crates.values()[0]
		g.body.position=box.node.position+Vector3.BACK*1.75
		await delay(0.5)
		await snap("enemy_box")
		press(KEY_F)
		await delay(0.3)
		assert(g.gear.open and g.gear.visible_loot()==box.stock)
		await snap("enemy_items")
		for id in box.stock.duplicate():
			if g.gear.kind(id) in g.gear.models.MELEE: continue
			if g.gear.kind(id)=="titan": assert(g.gear.compare(id,"",0)[1][2]==89)
			if DisplayServer.get_name()=="headless":
				g.gear.pickup_one(id)
			else:
				await RenderingServer.frame_post_draw
				var click=InputEventMouseButton.new()
				click.position=g.hud.buttons[id].get_center()
				click.button_index=MOUSE_BUTTON_LEFT
				click.pressed=true
				g._input(click)
				click.pressed=false
				g._input(click)
			while id in g.gear.pending_claims: await delay(0.05)
			assert(id not in box.stock)
		print("Recovered vest=",g.gear.life.titan," helmet=",g.gear.life.heavy," ammo=",g.ammo[1],"/",g.reserve[5]," scope=",g.gear.has("6x",1))
		if g.gear.life.titan!=89 or g.gear.life.heavy!=57 or g.ammo[1]!=3 or g.reserve[5]!=17 or not g.gear.has("6x",1):
			get_tree().quit(3)
			return
		await snap("recovered")
		press(KEY_TAB)
		await delay(0.5)
		assert(g.slot==1 and not g.paused and net.victory_left==0)
		g.fire()
		assert(g.ammo[1]==2)
		while net.victory_left<=0: await delay(0.1)
		await snap("victory")
		net.finish("CHIẾN THẮNG")
	while net.result=="": await delay(0.1)
	print("Live result ",net.result," hp=",g.hp)
	await snap("end")
	get_tree().quit(0 if net.result==("THẤT BẠI" if guest else "CHIẾN THẮNG") else 1)
