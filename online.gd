extends Node

const ENDPOINT="wss://red-mesa-khe-gio.thanhdoi-it96.workers.dev/v4"
const FEED_RECENT=5
const FEED_PAGE_SIZE=10
const LoginStore=preload("res://login_store.gd")
var remember_login=true
var save_failed=false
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

var token=""
var event_id=0
var reconnecting=false
var deadline=0
var retry_at=0
var returning=false
var plan=[]
var rule={}
var custom=false
var alive=0
var xp=0
var login_mode="guest"
var password=""
var feed=[]
var feed_open=false
var feed_page=0
var down=false
var bleed_end=0
var rescue_peer=""
var rescue_end=0
var rescue_duration=0
var pulse=0.0
var scores=[]
var kills=0
var assists=0
var damage=0
var seconds=0
var won=false
var recorded=false
var last_items=[]
var elapsed=0.0
var loading_match=false

func endpoint():
	if OS.has_feature("editor") and OS.get_environment("RED_MESA_LOCAL")=="1":
		return "ws://127.0.0.1:8787/v4"
	return ENDPOINT

func restore_team():
	if not Engine.has_meta("return_team"): return
	var session=Engine.get_meta("return_team")
	Engine.remove_meta("return_team")
	state=session.state
	socket=session.socket
	token=session.token
	event_id=session.event_id
	nickname=session.nickname
	hello=true
	timeout=18
	menu.refresh()

func back():
	if returning: return
	if not socket or token=="":
		g.switch_scene(false,false)
		return
	returning=true
	send({"op":"back"})

func connect_player(player_name,mode="guest",secret=""):
	if socket or reconnecting or not menu.can_play(): return
	login_mode=mode
	password=secret
	nickname=player_name.strip_edges()
	if nickname=="": nickname="Guard"
	Engine.set_meta("nickname",nickname)
	menu.status("Đang khôi phục phiên…" if mode=="restore" else "Đang kết nối…")
	open_socket()

func auto_login():
	if socket or not state.is_empty() or not menu.can_play(): return
	var saved=LoginStore.read()
	if not saved.is_empty(): connect_player(saved[0],"restore",saved[1])

func open_socket():
	socket=WebSocketPeer.new()
	socket.inbound_buffer_size=1048576
	socket.max_queued_packets=1024
	hello=false
	timeout=6 if reconnecting else 12
	ping=0
	if socket.connect_to_url(endpoint())!=OK: lost()

func send(data):
	if socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
		socket.send_text(JSON.stringify(data))

func disconnect_player(logout=false):
	if logout: LoginStore.clear()
	send({"op":"logout" if logout else "quit"})
	if socket: socket.poll()
	if socket: socket.close()
	socket=null
	token=""
	password=""
	event_id=0
	state={}
	reconnecting=false

func expired():
	disconnect_player()
	returning=false
	if g.online:
		if result=="": finish("MẤT KẾT NỐI")
	elif is_instance_valid(menu):
		menu.refresh()
		menu.status("Không thể kết nối. Kiểm tra mạng rồi thử lại.",true)

func lost():
	if socket: socket.close()
	socket=null
	if token=="":
		expired()
		return
	if not reconnecting:
		rescue_peer=""
		rescue_end=0
		reconnecting=true
		deadline=Time.get_ticks_msec()+30000
		if g.online:
			g.shooting=false
			g.pressed=false
			g.clear_aim()
			g.gear.pending_claims.clear()
		else: menu.status("Đang kết nối lại…",true)
	retry_at=Time.get_ticks_msec()+750

func _exit_tree():
	disconnect_player()

func feed_pages():
	return maxi(1,ceili(float(feed.size())/FEED_PAGE_SIZE))

func feed_rows():
	if not feed_open: return feed.slice(0,FEED_RECENT) if g.options.show_feed else []
	var first=feed_page*FEED_PAGE_SIZE
	return feed.slice(first,first+FEED_PAGE_SIZE)

func rescue_candidate():
	if down or victory_left>0 or g.hp<=0: return null
	var best=null
	var dist=2.8
	for player in peers.values():
		if not player.friend or not player.down or not player.received: continue
		var gap=g.body.position.distance_to(player.position)
		if gap>dist: continue
		if not g.combat.ray(g.body.position+Vector3.UP*g.eye_height(),player.position+Vector3.UP*0.5,1).is_empty(): continue
		best=player
		dist=gap
	return best

func begin_rescue():
	var player=rescue_candidate()
	if not player: return false
	g.auto_run=false
	g.shooting=false
	g.pressed=false
	g.clear_aim()
	g.burst=0
	rescue_peer=player.peer_id
	pulse=0.3
	send({"op":"rescue","target":rescue_peer})
	return true

func stop_rescue():
	if rescue_peer=="": return
	send({"op":"cancelRescue"})
	rescue_peer=""
	rescue_end=0

func fall(ms):
	stop_rescue()
	down=true
	bleed_end=Time.get_ticks_msec()+int(ms)
	g.cancel()
	g.clear_aim()
	g.primed=false
	g.pin_out=false
	g.released=false
	g.shooting=false
	g.pressed=false
	g.auto_run=false
	g.stance=2
	g.ground_body.disabled=not g.prone_fits(g.yaw)
	g.gear.pending_claims.clear()
	g.gear.open=false
	g.hud.clear_drag()
	g.hud.gallery_open=false
	g.zone.expanded=false
	g.options.close()
	g.pause_game(false)
	g.hud.queue_redraw()

func _physics_process(dt):
	if loading_match: return
	if reconnecting:
		var now=Time.get_ticks_msec()
		g.hud.queue_redraw()
		if now>=deadline:
			expired()
			return
		if not socket and now>=retry_at: open_socket()
	if not socket: return
	socket.poll()
	timeout-=dt
	if timeout<=0 or socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
		lost()
		return
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	if not hello:
		var build=Updates.read_build()
		if reconnecting: send({"op":"resume","token":token,"after":event_id,"build":build})
		elif login_mode=="restore":
			send({"op":"hello","mode":"restore","name":nickname,"ticket":password,"build":build})
			password=""
		else:
			send({"op":"hello","mode":login_mode,"name":nickname,"password":password,"build":build,"remember":remember_login})
			password=""
		hello=true
	ping-=dt
	if ping<=0:
		ping=3
		send({"op":"ping"})
	while socket and socket.get_available_packet_count()>0:
		var packet=JSON.parse_string(socket.get_packet().get_string_from_utf8())
		timeout=6 if reconnecting else 10
		if packet is Dictionary:
			if packet.has("event"): event_id=int(packet.event)
			if packet.op=="start" and DisplayServer.get_name()!="headless":
				loading_match=true
				g.loading.begin("KHE GIÓ   /   "+("CUSTOM" if packet.custom else "ĐẤU THƯỜNG"))
				g.loading.step(0.35,"Đang chuẩn bị trận đấu")
				await RenderingServer.frame_post_draw
				receive(packet)
				g.loading.step(0.9,"Đang đồng bộ đội hình")
				await RenderingServer.frame_post_draw
				g.loading.finish()
				loading_match=false
				return
			receive(packet)
	if not socket or reconnecting or not g.online or result!="" or returning: return
	elapsed+=dt
	if rescue_peer!="":
		pulse-=dt
		if g.paused or g.moving or down or not peers.has(rescue_peer) or not peers[rescue_peer].down:
			stop_rescue()
		elif pulse<=0:
			pulse=0.3
			send({"op":"holdRescue","target":rescue_peer})
	if victory_left>0:
		victory_left=maxf(0,victory_left-dt)
		if victory_left==0:
			finish("CHIẾN THẮNG")
			return
	for player in peers.values(): player.advance(dt)
	interval-=dt
	if interval<=0 and g.hp>0:
		interval=0.1 if alive>=12 else 0.066
		send_pose()

func xyz(v):
	return [snappedf(v.x,0.001),snappedf(v.y,0.001),snappedf(v.z,0.001)]

func vec(a):
	return Vector3(a[0],a[1],a[2])

func send_pose():
	var key=g.gear.guns[g.slot] if g.slot<3 else g.gear.models.current(g.gear.models.HELD[g.slot])
	var pose=[wrapf(g.yaw,-PI,PI),g.pitch,g.crouch,g.prone,g.ads,g.hp]
	for i in 5: pose[i]=snappedf(pose[i],0.001)
	var packet={"op":"state","pos":xyz(g.body.position),"pose":pose,"weapon":key,"landed":g.flight.phase=="ground"}
	if g.flight.phase=="ground":
		var items=g.gear.death_items()
		if items!=last_items:
			packet.items=items
			last_items=items
	send(packet)

func shot(key,quiet):
	seq+=1
	send({"op":"shot","seq":seq,"weapon":key,"quiet":quiet,"to":xyz(g.range_point.limit_length(640))})
	return seq

func finish(text):
	result=text
	g.options.close()
	g.gear.open=false
	g.zone.expanded=false
	g.hud.gallery_open=false
	g.pause_game(true)

func add_peer(member):
	if member.id==state.id or peers.has(member.id): return
	var player=preload("res://remote_player.gd").new()
	add_child(player)
	peers[member.id]=player
	player.setup(g,member,side==int(member.side))

func scoreboard(rows):
	scores=rows
	for row in rows:
		if row.id==state.id:
			kills=int(row.kills)
			assists=int(row.assists)
			damage=int(row.damage)

func remember(outcome):
	if recorded: return
	recorded=true
	g.options.record(nickname,outcome,kills,assists,damage,seconds if seconds>0 else int(elapsed),custom,xp)

func receive(d):
	var k=g.gear
	match d.op:
		"pong":
			# Catch up after a stalled frame or time spent in the background.
			if g.online and result=="" and victory_left<=0 and d.has("elapsed") and d.elapsed>g.zone.online_elapsed+0.3:
				g.zone.sync_online(d.elapsed)
		"session":
			token=d.token
			save_failed=false
			if login_mode in ["login","register"]:
				LoginStore.clear()
				if d.has("ticket"): save_failed=not LoginStore.save(nickname,d.ticket)
		"chat":
			if not g.online: menu.chat_received(d)
		"social":
			if not g.online and not state.is_empty(): menu.friends.receive(d)
		"notice":
			if not g.online: menu.status(d.text)
		"denied":
			if login_mode=="restore" and d.get("expired",false): LoginStore.clear()
			disconnect_player()
			menu.refresh()
			menu.status(d.text,true)
		"rooms":
			if not g.online: menu.rooms_received(d.rooms)
		"expired": expired()
		"upgrade":
			expired()
			if not g.online:
				menu.status("Cần cập nhật để tiếp tục.",true)
				Updates.check()
		"resumed":
			reconnecting=false
			timeout=10
			if returning: send({"op":"back"})
			elif g.online:
				if d.has("hp"): g.hp=int(d.hp)
				if down: bleed_end=Time.get_ticks_msec()+int(d.get("downMs",0))
				if d.get("phase")=="ground":
					g.body.position=vec(d.pos)
					g.body.velocity=Vector3.ZERO
				if d.elapsed>=0 and victory_left<=0 and result=="":
					g.zone.sync_online(d.elapsed)
				if g.flight.phase=="plane":
					g.flight.elapsed=maxf(0,d.elapsed)
					g.flight.requested=false
				last_items=[]
				g.tell("ĐÃ KẾT NỐI LẠI")
			else: menu.refresh()
		"correct":
			g.body.position=vec(d.pos)
			g.body.velocity=Vector3.ZERO
		"lobby":
			state=d
			if d.get("profile")!=null: nickname=d.profile.name
			if g.online:
				if not recorded: remember("RỜI TRẬN" if g.hp>0 else "ĐÃ GỤC")
				Engine.set_meta("return_team",{"state":state,"socket":socket,"token":token,"nickname":nickname,"event_id":event_id})
				socket=null
				g.switch_scene(false,false)
			else: menu.refresh()
		"error":
			if g.online: g.tell(d.text)
			else: menu.status(d.text,true)
		"joined":
			alive=int(d.alive)
			rule=d.rule
			g.flight.route(rule)
			g.zone.sync_online(0.0)
			g.zone.wall.visible=false
			g.flight.roster.append(d.member)
			add_peer(d.member)
		"start":
			if Updates.enabled and Updates.state in ["available","ready","error"]:
				disconnect_player()
				menu.refresh()
				return
			state.id=d.id
			state.team=d.team
			plan=d.plan
			rule=d.rule
			custom=d.custom
			alive=int(d.alive)
			g.options.close()
			for member in d.roster:
				if member.id==state.id:
					if state.get("profile")!=null: nickname=member.name
					Engine.set_meta("nickname",nickname)
					side=int(member.side)
					g.spawn_id=int(member.spawn)
			g.match_seed=int(d.seed)
			g.online=true
			g.start_play()
			g.flight=preload("res://insertion.gd").new()
			g.add_child(g.flight)
			g.flight.setup(g,d)
			for member in d.roster: add_peer(member)
			send_pose()
		"flight":
			rule=d.rule
			alive=int(d.alive)
			g.flight.route(rule)
			g.flight.board(d.elapsed)
			g.zone.sync_online(d.elapsed)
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
		"down":
			if d.id==state.id: fall(d.ms)
			elif peers.has(d.id):
				var player=peers[d.id]
				player.down=true
				player.hp=100
				player.prone=1
				player.crouch=0
				if player.friend: g.tell(player.tag+" CẦN CỨU")
		"rescue":
			if d.ms<=0:
				if d.target==state.id: rescue_end=0
				elif d.by==state.id and d.target==rescue_peer:
					rescue_end=0
					rescue_peer=""
			elif d.target==state.id or (d.by==state.id and rescue_peer==d.target):
				rescue_duration=int(d.ms)
				rescue_end=Time.get_ticks_msec()+rescue_duration
		"revived":
			if d.id==state.id:
				down=false
				g.hp=int(d.hp)
				rescue_end=0
				g.change_stance(1)
				g.combat.sound("heal")
				g.tell("ĐÃ ĐƯỢC CỨU   •   %d HP" % g.hp)
			elif peers.has(d.id):
				peers[d.id].down=false
				peers[d.id].hp=int(d.hp)
				if peers[d.id].friend: g.tell(peers[d.id].tag+" ĐÃ ĐƯỢC CỨU")
		"healed":
			g.hp=int(d.hp)
			g.kits=maxi(g.kits-1,0)
			g.combat.sound("heal")
		"hurt":
			for id in d.life: k.life[id]=int(d.life[id])
			for slot in k.armor.keys():
				if not d.armor.has(slot):
					k.bag.erase(k.armor[slot])
					k.armor.erase(slot)
					g.rig.refresh()
			g.combat.hurt(vec(d.pos),int(d.amount),d.head)
			g.hp=int(d.hp)
			if g.hp==0: g.die()
		"claim": k.resolve_claim(d.key,d.ok)
		"taken":
			if g.hud.held is String and g.hud.held==d.key: g.hud.clear_drag()
			k.remove_source(d.key)
		"drop":
			if d.item in k.ITEMS or d.item in k.RESERVES or d.item in g.Weapons.PROFILE or d.item in k.models.MELEE:
				k.stash(d.item,vec(d.pos),int(d.amount),int(d.hp),d.key)
		"out":
			alive=int(d.alive)
			g.flight.roster=g.flight.roster.filter(func(member): return member.id!=d.id)
			scoreboard(d.scores)
			g.hud.queue_redraw()
			var reason={"frag":"Lựu đạn","zone":"Vòng bo","leave":"Rời trận","timeout":"Mất kết nối","melee":"Chảo","axe":"Rìu","crowbar":"Xà beng"}.get(d.weapon,d.weapon)
			feed.push_front({"by":d.by,"target":d.name,"reason":reason,"mine":d.killer==state.id})
			if d.id==state.id:
				down=false
				rescue_end=0
			if d.id==state.id and g.hp>0:
				g.hp=0
				g.die()
			g.zone.pins.erase(d.id)
			if peers.has(d.id):
				peers[d.id].queue_free()
				peers.erase(d.id)
		"end":
			rescue_peer=""
			rescue_end=0
			alive=int(d.alive)
			xp=int(d.xp)
			scoreboard(d.scores)
			seconds=int(d.seconds)
			won=int(d.winner)==side
			remember("CHIẾN THẮNG" if won else "THẤT BẠI")
			if won and g.hp>0 and g.flight.phase=="ground":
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
