extends Node

const ENDPOINT="wss://red-mesa-khe-gio.thanhdoi-it96.workers.dev/v2"
var g
var menu
var socket
var state={}
var nickname=""
var timeout=0.0
var ping=0.0
var interval=0.0
var hello=false
var peers={}
var side=-1
var result=""
var victory_left=0.0
var seq=0

func connect_player(player_name):
	if socket: return
	nickname=player_name.strip_edges()
	if nickname=="": nickname="Guard"
	Engine.set_meta("nickname",nickname)
	menu.status("Đang kết nối tới Cloudflare…")
	socket=WebSocketPeer.new()
	socket.inbound_buffer_size=1048576
	hello=false
	timeout=12
	ping=0
	if socket.connect_to_url(ENDPOINT)!=OK: lost()

func send(data):
	if socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(data))

func disconnect_player():
	if socket: socket.close()
	socket=null
	state={}

func lost():
	disconnect_player()
	if g.online:
		if result=="": finish("MẤT KẾT NỐI")
	elif menu and is_instance_valid(menu):
		menu.refresh()
		menu.status("Không thể kết nối. Kiểm tra mạng rồi thử lại.",true)

func _exit_tree():
	disconnect_player()

func _physics_process(dt):
	if not socket: return
	socket.poll()
	timeout-=dt
	if timeout<=0 or socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		lost()
		return
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	if not hello:
		send({"op":"hello","name":nickname})
		hello=true
	ping-=dt
	if ping<=0:
		ping=8
		send({"op":"ping"})
	while socket and socket.get_available_packet_count()>0:
		var packet=JSON.parse_string(socket.get_packet().get_string_from_utf8())
		timeout=24
		if packet is Dictionary: receive(packet)
	if not g.online or result!="": return
	if victory_left>0:
		victory_left=maxf(0,victory_left-dt)
		if victory_left==0:
			finish("CHIẾN THẮNG")
			return
	for player in peers.values(): player.advance(dt)
	interval-=dt
	if interval<=0 and g.hp>0:
		interval=0.066
		send_pose()

func xyz(v):
	return [snappedf(v.x,0.001),snappedf(v.y,0.001),snappedf(v.z,0.001)]

func vec(a):
	return Vector3(a[0],a[1],a[2])

func send_pose():
	var key=g.gear.guns[g.slot] if g.slot<3 else g.gear.models.current(g.gear.models.HELD[g.slot])
	var pose=[wrapf(g.yaw,-PI,PI),g.pitch,g.crouch,g.prone,g.ads,g.hp]
	for i in 5: pose[i]=snappedf(pose[i],0.001)
	send({"op":"state","pos":xyz(g.body.position),"pose":pose,"weapon":key,"armor":g.gear.armor,"landed":g.flight.phase=="ground"})

func shot(key,quiet):
	seq+=1
	send({"op":"shot","seq":seq,"weapon":key,"quiet":quiet,"to":xyz(g.range_point.limit_length(640))})
	return seq

func finish(text):
	result=text
	g.gear.open=false
	g.zone.expanded=false
	g.hud.gallery_open=false
	g.pause_game(true)
	if socket: socket.close()

func receive(d):
	var k=g.gear
	match d.op:
		"lobby":
			state=d
			menu.refresh()
		"error": menu.status(d.text,true)
		"start":
			for member in d.roster:
				if member.id==state.id:
					side=int(member.side)
					g.spawn_id=int(member.spawn)
			g.match_seed=int(d.seed)
			g.online=true
			g.start_play()
			g.flight=preload("res://insertion.gd").new()
			g.add_child(g.flight)
			g.flight.setup(g,d)
			for member in d.roster:
				if member.id==state.id: continue
				var player=preload("res://remote_player.gd").new()
				add_child(player)
				peers[member.id]=player
				player.setup(g,member,side==int(member.side))
			send_pose()
		"flight": g.flight.board(d.elapsed)
		"jump":
			if d.id==state.id: g.flight.exit_plane(d.progress)
			elif peers.has(d.id): peers[d.id].set_phase("chute")
		"mark":
			if d.id==state.id or (peers.has(d.id) and peers[d.id].friend):
				g.zone.set_pin(d.id,d.name,d.at)
		"crate": k.add_crate(d)
		"state":
			if peers.has(d.id): peers[d.id].snapshot(vec(d.pos),d)
		"shot":
			if not peers.has(d.id): return
			var player=peers[d.id]
			if d.weapon in k.models.MELEE:
				player.swing=0.56
				g.combat.world_sound("swing",player.position,9,-9)
				return
			var muzzle=player.rig.barrel.global_position
			var radius=[235,185,120][g.Weapons.family(d.weapon)]
			g.combat.world_sound(g.combat.report(d.weapon,d.quiet),muzzle,radius*(0.32 if d.quiet else 1.0),-19 if d.quiet else -7)
			player.kick=0.041
			if not d.quiet: g.combat.particles(muzzle,3)
			g.combat.beam(muzzle,muzzle+muzzle.direction_to(vec(d.to))*0.7,"ffdf89")
		"blast":
			if peers.has(d.id): g.combat.explode(vec(d.pos),4 if d.smoke else 3,true,peers[d.id].friend or g.flight.phase!="ground")
		"hurt": g.combat.hurt(vec(d.pos),int(d.amount),d.head)
		"claim": k.resolve_claim(d.key,d.ok)
		"taken":
			if g.hud.held is String and g.hud.held==d.key: g.hud.clear_drag()
			k.remove_source(d.key)
		"drop":
			if d.item in k.ITEMS or d.item in k.RESERVES or d.item in g.Weapons.PROFILE or d.item in k.models.MELEE:
				k.stash(d.item,vec(d.pos),int(d.amount),int(d.hp),d.key)
		"out":
			g.zone.pins.erase(d.id)
			if peers.has(d.id):
				g.tell(peers[d.id].tag+" ĐÃ GỤC")
				peers[d.id].queue_free()
				peers.erase(d.id)
		"end":
			if int(d.winner)==side and g.hp>0 and g.flight.phase=="ground":
				victory_left=45.0
				g.zone.outside=false
				g.zone.wall.visible=false
				g.combat.reset()
				g.cancel()
				g.primed=false
				g.pin_out=false
				g.shooting=false
				g.pressed=false
				g.hud.queue_redraw()
			else: finish("CHIẾN THẮNG" if int(d.winner)==side else "THẤT BẠI")
