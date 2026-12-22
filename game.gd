extends Node3D

const Weapons=preload("res://weapons.gd")
const RESERVE=[150,42,48,4,3,90,6]
const HOLD_TIME=0.18
const FUSE=3.5
const RELEASE_AT=0.18
const THROW_DURATION=0.56
const NAMES=["CARBINE","SHOTGUN","REVOLVER","LỰU ĐẠN","KHÓI","CẬN CHIẾN"]
const MODES=["TỰ ĐỘNG","LOẠT 3","TỪNG VIÊN"]
const SPAWN=Vector3(0,0.02,4.0)
var world
var survival=true
var zone
var round_id=0
var spawn_id=0
var gear=preload("res://equipment.gd").new()
var rig=preload("res://guard.gd").new()
var combat=preload("res://combat.gd").new()
var hud=preload("res://hud.gd").new()
var body=CharacterBody3D.new()
var camera=Camera3D.new()
var capsule=CapsuleShape3D.new()
var collider=CollisionShape3D.new()
var ground_body=CollisionShape3D.new()
var ground_query=PhysicsShapeQueryParameters3D.new()
var yaw=0.0
var pitch=-0.046
var free_yaw=0.0
var free_pitch=0.0
var kick=0.0
var sway=0.0
var chain=0
var since_shot=1.0
var stance=0
var crouch=0.0
var prone=0.0
var crawling=false
var posture=0.0
var lean=0.0
var ads=0.0
var sprint_blend=0.0
var stamina=100.0
var hp=100
var kits=3
var drinks=2
var boost=0.0
const BOOST_SECONDS=30.0
const BOOST_SPEED=1.18
var slash_hit=false
var slot=0
var pending=0
var last_gun=0
var ammo=[0,0,0]
var reserve=RESERVE.duplicate()
var task=""
var duration=0.0
var left=0.0
var cooldown=0.0
var burst=0
var continuous_trigger=false
var shoulder=1
var first_person=false
var paused=false
var shooting=false
var aiming=false
var sighted=false
var right_down=false
var right_time=0.0
var sight_blend=0.0
var pin_out=false
var released=false
var moving=false
var running=false
var auto_run=false
var pressed=false
var cooking=0.0
var hold_throw=0.0
var primed=false
var held_slot=0
var step=0.0
var vault_start=Vector3.ZERO
var vault_end=Vector3.ZERO
var note=""
var note_time=0.0
var range_point=Vector3.ZERO
var exhausted=false
var steady=false
var testing=false
var online=false
var flight
var match_seed=0
var in_menu=false
var options=preload("res://options.gd").new()
var net=preload("res://online.gd").new()
var loading=preload("res://loading.gd").new()
var initializing=true

func profile(index):
	return Weapons.get_stats(gear.guns[index])

func stock(index):
	return reserve[profile(index).pool]

func reset_ammo():
	reserve=RESERVE.duplicate()
	for i in 3: ammo[i]=profile(i).capacity if gear.equipped(i) else 0

func recoil(index):
	var p=profile(index)
	var brake=0.72 if gear.has("brake",index) else 1.0
	return Vector2(p.horizontal*(0.52 if gear.has("stock",index) else 1.0),p.vertical*(0.78 if gear.has("grip",index) else 1.0))*brake

func clear_aim():
	right_down=false
	sighted=false
	aiming=false

func aim_button(down):
	if slot>=3 or task!="": return
	if down:
		right_time=0
		right_down=true
		aiming=true
	elif right_down:
		right_down=false
		sighted=not sighted if right_time<HOLD_TIME else false
		aiming=sighted

func start_loadout():
	reset_ammo()
	boost=0
	drinks=0 if survival else 2
	step=0
	if survival:
		slot=5
		reserve.fill(0)
		ammo.fill(0)
		kits=0
		body.position=world.spawns[spawn_id]
		yaw=world.spawn_angles[spawn_id]
		zone.reset()
		tell("TAB   NHẶT SÚNG    •    M   BẢN ĐỒ")
	else: body.position=SPAWN

func _ready():
	testing=OS.has_feature("editor") and "--verify" in OS.get_cmdline_user_args()
	survival="--valley" in OS.get_cmdline_user_args() if testing else not Engine.get_meta("training",false)
	get_window().title="DogG"
	add_child(loading)
	if DisplayServer.get_name()!="headless":
		DisplayServer.set_icon(preload("res://brand/dogg.svg").get_image())
		if not testing and (not OS.has_feature("editor") or "--script" not in OS.get_cmdline_args()):
			var target="KHE GIÓ" if survival else "SÂN TẬP"
			loading.begin(target if Engine.get_meta("direct_play",false) else "")
			await RenderingServer.frame_post_draw
	world=preload("res://valley.gd").new() if survival else preload("res://desert.gd").new()
	add_child(world)
	if loading.visible:
		loading.step(0.52,"Đang tải trang bị")
		await RenderingServer.frame_post_draw
	if survival:
		zone=preload("res://zone.gd").new()
		add_child(zone)
		zone.setup(self)
	add_child(body)
	body.name="Player"
	start_loadout()
	body.floor_snap_length=0.38
	body.collision_layer=4
	body.collision_mask=3
	capsule.radius=0.275
	capsule.height=1.84
	collider.shape=capsule
	collider.position.y=0.92
	body.add_child(collider)
	# A horizontal capsule protects the guard's head and boots while crawling.
	var horizontal=CapsuleShape3D.new()
	horizontal.radius=0.26
	horizontal.height=1.83
	ground_body.shape=horizontal
	ground_body.rotation.x=PI/2
	ground_body.position=Vector3(0,0.285,0.35)
	ground_body.disabled=true
	body.add_child(ground_body)
	ground_query.shape=horizontal.duplicate()
	ground_query.shape.radius-=0.008
	ground_query.shape.height-=0.016
	ground_query.collision_mask=3
	add_child(camera)
	camera.near=0.035
	camera.far=1350 if survival else 205
	body.add_child(rig)
	add_child(gear)
	gear.setup(self)
	rig.setup(world,camera,gear)
	rig.equip(slot)
	if loading.visible:
		loading.step(0.8,"Đang chuẩn bị âm thanh")
		await RenderingServer.frame_post_draw
	add_child(combat)
	combat.setup(self)
	hud.g=self
	add_child(hud)
	update_camera(1.0)
	net.g=self
	add_child(net)
	add_child(options)
	options.setup(self)
	initializing=false
	loading.finish()
	if testing:
		var test=load("res://tests/check.gd").new()
		add_child(test)
		test.run(self)
	elif Engine.get_meta("direct_play",false):
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	else:
		in_menu=true
		hud.visible=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		rig.preview=true
		rig.equip(5)
		rig.refresh()
		body.position=world.at(-48,64)
		body.rotation.y=2.42
		camera.position=body.position+Vector3(0,1.15,2.94)
		camera.look_at(body.position+Vector3(-1.29,0.98,0))
		camera.fov=48
		gear.visible=false
		net.menu=preload("res://lobby.gd").new()
		add_child(net.menu)
		net.menu.setup(self)
		move_child(options,-1)
		net.restore_team()
		if OS.has_feature("editor") and "--network-test" in OS.get_cmdline_user_args():
			var probe=load("res://tests/network.gd").new()
			add_child(probe)
			probe.run(self)

func play_solo():
	if loading.visible or not net.menu.can_play(): return
	loading.begin("KHE GIÓ   /   CHƠI ĐƠN")
	if loading.visible: await RenderingServer.frame_post_draw
	if in_menu and not online: start_play()
	loading.finish()

func start_play():
	if not online and not net.menu.can_play(): return
	in_menu=false
	net.menu.queue_free()
	if not online: net.disconnect_player()
	gear.visible=true
	hud.visible=true
	rig.preview=false
	gear.guns.fill("")
	gear.armor.clear()
	start_loadout()
	rig.equip(slot)
	rig.refresh()
	if online:
		gear.reset()
		tell("ĐỘI %d    •    KHE GIÓ" % (net.side+1))
	body.rotation.y=yaw
	update_camera(1.0)
	pause_game(false)

func switch_scene(training,direct):
	net.disconnect_player()
	Engine.set_meta("training",training)
	Engine.set_meta("direct_play",direct)
	get_tree().reload_current_scene.call_deferred()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not initializing and is_node_ready() and not testing and not in_menu and hp>0:
		pause_game(true)

func pause_game(value):
	paused=value
	if paused and primed and not pin_out: primed=false
	if not paused and primed and pin_out and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): throw_grenade()
	shooting=false
	pressed=false
	clear_aim()
	world.set_process(online or not paused)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if paused or testing or (survival and zone.expanded) else Input.MOUSE_MODE_CAPTURED
	hud.queue_redraw()

func tell(msg):
	note=msg
	note_time=1.65

func reset():
	hp=100
	stance=0
	stamina=100
	kits=3
	slot=0
	last_gun=0
	pin_out=false
	released=false
	sight_blend=0
	auto_run=false
	primed=false
	cooking=0
	cooldown=0
	continuous_trigger=false
	pitch=-0.046
	yaw=0
	free_yaw=0
	free_pitch=0
	kick=0
	sway=0
	chain=0
	since_shot=1
	ads=0
	lean=0
	crouch=0
	prone=0
	posture=0
	crawling=false
	ground_body.disabled=true
	sprint_blend=0
	hold_throw=0
	first_person=false
	shoulder=1
	round_id+=1
	if survival: spawn_id=(spawn_id+7)%world.spawns.size()
	start_loadout()
	body.velocity=Vector3.ZERO
	cancel()
	gear.reset()
	rig.equip(slot)
	rig.refresh()
	combat.reset()
	pause_game(false)
	tell("KHE GIÓ   •   VÁN MỚI" if survival else "ĐÃ ĐẶT LẠI SÂN TẬP")

func die():
	if survival:
		zone.expanded=false
		gear.open=false
		hud.gallery_open=false
		paused=false
	if pin_out:
		combat.toss(slot,maxf(0.01,FUSE-cooking),rig.gun.global_position,Vector3.ZERO)
		if primed: reserve[slot]-=1
		pin_out=false
	if online:
		options.close()
		hud.queue_redraw()
	cancel()
	primed=false
	shooting=false
	aiming=false
	auto_run=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _input(event):
	if initializing: return
	if options.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			options.close()
			get_viewport().set_input_as_handled()
		return
	if in_menu or net.reconnecting or net.returning: return
	if online and not paused and not zone.expanded and net.result=="" and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_L:
			net.feed_open=not net.feed_open
			net.feed_page=0
			hud.queue_redraw()
			return
		if net.feed_open and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_ESCAPE]:
			if event.keycode==KEY_ESCAPE: net.feed_open=false
			else: net.feed_page=clampi(net.feed_page+(1 if event.keycode==KEY_PAGEDOWN else -1),0,net.feed_pages()-1)
			hud.queue_redraw()
			return
	if online and net.rescue_peer!="":
		if event is InputEventKey and event.keycode==KEY_F and not event.pressed:
			net.stop_rescue()
		elif event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_F1,KEY_W,KEY_A,KEY_S,KEY_D]:
			net.stop_rescue()
		elif not event is InputEventMouseMotion: return
	if online and net.down and not paused:
		if event is InputEventMouseButton and not zone.expanded: return
		if event is InputEventKey and event.keycode not in [KEY_ESCAPE,KEY_F1,KEY_M]: return
	if event is InputEventKey and event.pressed and not event.echo:
		if online and (net.result!="" or hp<=0):
			if event.keycode in [KEY_ESCAPE,KEY_ENTER]: net.back()
			return
		if online and net.victory_left>0 and event.keycode==KEY_ENTER and not (gear.open or paused or zone.expanded):
			net.finish("CHIẾN THẮNG")
			return
		if online and event.keycode in [KEY_F5,KEY_F6]: return
		if event.keycode==KEY_F6:
			switch_scene(survival,true)
			return
		if survival and zone.won:
			if event.keycode in [KEY_F5,KEY_ENTER]: reset()
			return
		if survival and not paused and hp>0 and (event.keycode==KEY_M or (zone.expanded and event.keycode==KEY_ESCAPE)):
			if primed: return
			zone.expanded=not zone.expanded
			shooting=false
			pressed=false
			burst=0
			clear_aim()
			auto_run=false
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if zone.expanded or testing else Input.MOUSE_MODE_CAPTURED
			hud.queue_redraw()
			return
	if survival and zone.expanded and not paused:
		zone.map_input(event)
		return
	if online and not paused and flight.phase!="ground":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_F1,KEY_ESCAPE]: pause_game(true)
			elif event.keycode==KEY_SPACE: flight.jump()
		if event is InputEventMouseMotion and flight.phase!="plane":
			yaw-=event.screen_relative.x*0.0024*options.sensitivity
			pitch=clampf(pitch-event.screen_relative.y*0.0024*options.sensitivity,-1.3,0.9)
		return
	if hud.gallery_open:
		hud.gallery_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F3 and hp>0 and (not paused or gear.open):
		if not primed and task=="":
			if survival: zone.expanded=false
			hud.open_gallery()
		return
	if gear.open:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_TAB, KEY_ESCAPE, KEY_ENTER: gear.toggle()
				KEY_1, KEY_2, KEY_3: gear.selected=event.keycode-KEY_1
				KEY_Q: gear.next_source()
				KEY_F:
					var item=hud.hit_area(hud.buttons,hud.cursor)
					if hud.held==null and item in gear.visible_loot(): gear.pickup_one(item)
		elif event is InputEventMouseButton or event is InputEventMouseMotion:
			hud.inventory_input(event)
		hud.queue_redraw()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F5 or (event.keycode==KEY_ENTER and hp==0):
			reset()
			return
		if hp==0: return
		if event.keycode in [KEY_ESCAPE,KEY_F1]:
			pause_game(not paused)
			return
		if paused:
			if event.keycode==KEY_ENTER: pause_game(false)
			if event.keycode==KEY_O: options.settings()
			if event.keycode==KEY_X:
				if online: net.back()
				else: switch_scene(false,false)
			return
		match event.keycode:
			KEY_TAB:
				if survival: zone.expanded=false
				if task=="" and not primed: gear.toggle()
				else: tell("HOÀN TẤT THAO TÁC TRƯỚC")
			KEY_F2:
				if survival: return
				combat.hostile=not combat.hostile
				for t in combat.targets: t.delay=randf_range(1.0,4.0)
				tell("BIA BẮN TRẢ" if combat.hostile else "LUYỆN TẬP")
			KEY_C: change_stance(0 if stance==1 else 1)
			KEY_Z: change_stance(0 if stance==2 else 2)
			KEY_SPACE: jump_or_vault()
			KEY_V: first_person=not first_person
			KEY_T: shoulder*=-1
			KEY_EQUAL: auto_run=not auto_run
			KEY_B:
				if gear.family(slot)==Weapons.RIFLE and profile(slot).automatic:
					gear.fire_modes[slot]=(gear.fire_modes[slot]+1)%3
					burst=0
					combat.sound("click")
			KEY_R:
				if primed and slot==3 and not pin_out:
					pin_out=true
					cooking=0
					combat.sound("metal")
				else: reload_weapon()
			KEY_Y: drink_energy()
			KEY_H:
				if task=="" and not primed:
					if hp<100 and kits>0: act("heal",2.4)
					else: tell("ĐẦY MÁU" if hp>=100 else "HẾT TÚI CỨU THƯƠNG")
			KEY_F:
				if online and task=="" and not primed and net.begin_rescue(): return
				var nearby=gear.nearby()
				if survival and (task!="" or primed): return
				if not gear.nearby_boxes().is_empty(): gear.toggle()
				elif not nearby.is_empty(): gear.pickup_one(nearby.front())
				elif near_supply():
					for i in RESERVE.size(): reserve[i]=maxi(reserve[i],RESERVE[i])
					kits=maxi(kits,3)
					drinks=maxi(drinks,2)
					combat.sound("heal")
					tell("ĐÃ TIẾP TẾ")
				else: tell("KHÔNG CÓ ĐỒ GẦN ĐÂY" if survival else "LẠI GẦN THÙNG CÓ DẤU +")
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: swap(event.keycode-KEY_1)
			KEY_G: swap(4 if slot==3 else 3)
			KEY_X: swap(last_gun if slot==5 else 5)
			KEY_M: melee()
	if paused or hp<=0: return
	if online and net.victory_left>0 and event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]: return
	if event is InputEventMouseMotion:
		var rel=event.screen_relative*options.sensitivity*lerpf(0.0024,0.0011,ads)
		if Input.is_key_pressed(KEY_ALT):
			free_yaw=clampf(free_yaw-rel.x,-2.83,2.83)
			free_pitch=clampf(free_pitch-rel.y,-0.85,0.85)
		else:
			yaw-=rel.x
			pitch=clampf(pitch-rel.y,-1.06,1.04)
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				if event.pressed and primed:
					if not pin_out:
						primed=false
						shooting=false
					else: tell("ĐÃ RÚT CHỐT • THẢ ĐỂ NÉM")
				else: aim_button(event.pressed)
			MOUSE_BUTTON_LEFT:
				shooting=event.pressed
				if shooting:
					if task in ["reload","heal","drink"]: cancel()
					pressed=true
					if slot in [3,4] and not primed and task=="" and cooldown<=0:
						if reserve[slot]>0:
							primed=true
							pin_out=false
							released=false
							cooking=0
						else: tell("HẾT LỰU ĐẠN")
				elif primed:
					throw_grenade()
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var step_dir=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
					for j in range(1,4):
						var candidate=posmod(slot+j*step_dir,3)
						if gear.equipped(candidate):
							swap(candidate)
							break
			MOUSE_BUTTON_MIDDLE:
				if event.pressed: melee()

func near_supply():
	return not survival and body.position.distance_to(world.supply)<2.5

func cancel():
	if task=="melee" and slot!=5: rig.equip(slot)
	task=""
	left=0
	burst=0

func act(action,time):
	if online and action=="heal": net.send({"op":"healing"})
	clear_aim()
	task=action
	duration=time
	left=time
	burst=0

func action_fraction():
	return clampf(1.0-left/duration,0,1) if task!="" else 0.0

func swap(index):
	if index<3 and not gear.equipped(index):
		tell("Ô SÚNG TRỐNG")
		return
	if primed or task in ["vault","throw"] or index==slot: return
	pending=index
	act("switch",0.27)
	combat.sound("click")

func reload_weapon():
	if slot>=3 or task!="" or ammo[slot]>=gear.capacity(slot): return
	if stock(slot)==0:
		tell("HẾT ĐẠN DỰ TRỮ")
		return
	combat.sound("click")
	act("reload",gear.reload_time(slot))

func drink_energy():
	if task!="" or primed or hp<=0: return
	if drinks<=0:
		tell("HẾT NƯỚC TĂNG LỰC")
		return
	if boost>0:
		tell("ĐANG TĂNG TỐC")
		return
	act("drink",1.65)
	combat.sound("drink")

func melee():
	if task!="" or primed or cooldown>0: return
	act("melee",0.56)
	cooldown=0.64
	slash_hit=false
	rig.equip(5)

func throw_grenade():
	primed=false
	held_slot=slot
	reserve[slot]-=1
	released=false
	act("throw",THROW_DURATION)
	cooldown=0.58

func update_throw(dt):
	if pin_out:
		cooking+=dt
		if cooking>=FUSE:
			if primed: reserve[slot]-=1
			primed=false
			pin_out=false
			released=true
			held_slot=slot
			cooking=0
			hold_throw=0
			act("throw",0.38)
			combat.explode(rig.gun.global_position,slot)
			return
	if task=="throw" and not released and duration-left>=RELEASE_AT:
		released=true
		var launch=combat.launch()
		var hit=combat.ray(launch[0],rig.gun.global_position,1)
		var at=rig.gun.global_position if hit.is_empty() else hit.position+hit.normal*0.07
		combat.toss(held_slot,FUSE-cooking if held_slot==3 else 1.45,at,launch[1])
		pin_out=false
		cooking=0
		rig.hide_payload()

func finish():
	var end=task
	cancel()
	match end:
		"drink":
			if online: net.send({"op":"open","item":"drink"})
			drinks-=1
			boost=BOOST_SECONDS
			combat.sound("heal")
		"heal":
			if online:
				net.send({"op":"heal"})
				return
			hp=mini(hp+75,100)
			kits-=1
			combat.sound("heal")
		"reload":
			var take=mini(gear.capacity(slot)-ammo[slot],stock(slot))
			ammo[slot]+=take
			reserve[profile(slot).pool]-=take
			combat.sound("metal")
		"switch":
			slot=pending
			if slot<3: last_gun=slot
			rig.equip(slot)
		"throw":
			if reserve[held_slot]<=0: swap(last_gun if gear.equipped(last_gun) else 5)
		"vault":
			combat.emit_noise("land","TIẾP ĐẤT",30.0,-10)
			body.position=vault_end
			body.velocity=Vector3.ZERO

func prone_fits(angle):
	ground_query.transform=Transform3D(Basis(Vector3.UP,angle),body.position)*ground_body.transform
	return get_world_3d().direct_space_state.intersect_shape(ground_query,1).is_empty()

func change_stance(to):
	if task in ["vault","throw"] or primed or not body.is_on_floor(): return
	if to==2 and not prone_fits(yaw):
		tell("KHÔNG ĐỦ CHỖ ĐỂ NẰM")
		return
	if to<stance:
		var test=PhysicsShapeQueryParameters3D.new()
		var shape=CapsuleShape3D.new()
		shape.radius=capsule.radius-0.008
		shape.height=[1.91,1.43][to]
		test.shape=shape
		test.transform=Transform3D(Basis.IDENTITY,body.position+Vector3.UP*(shape.height/2+0.015))
		test.collision_mask=3
		if not get_world_3d().direct_space_state.intersect_shape(test,1).is_empty():
			tell("KHÔNG ĐỦ CHỖ")
			return
	if to!=0: auto_run=false
	stance=to
	ground_body.disabled=to!=2

func jump_or_vault():
	if not body.is_on_floor() or task in ["vault","throw"] or primed: return
	if stance>0:
		change_stance(0)
		return
	if stamina<9: return
	if task in ["heal","drink"]: cancel()
	var dir=-body.basis.z
	var start=body.position+Vector3.UP*0.61
	var hit=combat.ray(start,start+dir*1.12,1)
	if not hit.is_empty() and hit.collider.is_in_group("vault"):
		var land=Vector3(hit.position.x,body.position.y,hit.position.z)+dir*1.94
		var top=body.position+Vector3.UP*1.39
		if combat.ray(top,land+Vector3.UP*1.39,1).is_empty() and combat.ray(land+Vector3.UP*1.39,land+Vector3.UP*0.1,3).is_empty():
			vault_start=body.position
			vault_end=land
			act("vault",0.62)
			combat.emit_noise("jump","VƯỢT RÀO",20.0,-14)
			stamina-=9
			return
	body.velocity.y=6.4
	stamina-=9
	combat.emit_noise("jump","NHẢY",20.0,-14)

func move_player(dt):
	var axis=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	if axis.y!=0: auto_run=false
	if auto_run: axis.y=-1
	if stance==2 and not is_equal_approx(yaw,body.rotation.y) and not prone_fits(yaw):
		yaw=body.rotation.y
	body.rotation.y=yaw
	var dir=body.basis*Vector3(axis.x,0,axis.y).normalized()
	moving=axis.length()>0
	var alt=Input.is_key_pressed(KEY_ALT)
	if not alt:
		free_yaw=lerpf(free_yaw,0,1-exp(-dt*16))
		free_pitch=lerpf(free_pitch,0,1-exp(-dt*16))
	var target_lean=float(int(Input.is_key_pressed(KEY_E))-int(Input.is_key_pressed(KEY_Q)))
	if not combat.ray(body.position+Vector3.UP*eye_height(),body.position+Vector3.UP*eye_height()+body.basis.x*target_lean*0.43,1).is_empty():
		target_lean=0
	if right_down:
		right_time+=dt
		if right_time>=HOLD_TIME: sighted=false
	var aim=aiming and slot<3 and task=="" and not alt
	if stamina<=0: exhausted=true
	if stamina>=22: exhausted=false
	running=(Input.is_key_pressed(KEY_SHIFT) or auto_run) and not exhausted and stance==0 and posture<0.1 and axis.y<0 and not aim and not shooting and task=="" and not primed
	steady=aim and not moving and not exhausted and Input.is_key_pressed(KEY_SHIFT)
	stamina=clampf(stamina+dt*(-18.0 if steady else (-13.0 if running else 9.0)),0,100)
	var speed=7.35*(BOOST_SPEED if boost>0 else 1.0) if running else 4.23
	if Input.is_key_pressed(KEY_CTRL) and not running: speed=1.68
	if survival and body.position.y<world.WATER: speed*=0.63
	if stance==1 or posture>0.15: speed=minf(speed,2.13)
	if stance==2 or posture>1.1: speed=0.94 if axis.y<0 else 0.7
	if aim: speed*=0.61
	if task in ["heal","drink"]: speed*=0.22
	lean=move_toward(lean,0 if running or stance==2 else target_lean,dt*6.5)
	ads=move_toward(ads,1 if aim else 0,dt*(10.0 if gear.has("dot",slot) else 6.9))
	sight_blend=move_toward(sight_blend,1.0 if aim and sighted else 0.0,dt*8.0)
	sprint_blend=move_toward(sprint_blend,1 if running else 0,dt*6.3)
	# Pass through a crouch instead of interpolating directly through the floor.
	posture=move_toward(posture,stance,dt*(4.25 if posture>1.0 else 5.5))
	prone=smoothstep(1.0,2.0,posture)
	pitch=maxf(pitch,lerpf(-1.06,-0.22,prone))
	crouch=smoothstep(0,1,posture)-prone
	hold_throw=move_toward(hold_throw,1 if primed else 0,dt*7)
	capsule.height=1.91-0.48*crouch-1.30*prone
	collider.position.y=capsule.height/2
	if task=="vault":
		var f=action_fraction()
		body.position=vault_start.lerp(vault_end,f)+Vector3.UP*1.32*minf(1.0,sin(PI*f)*1.78)
		return
	var accel=34.0 if body.is_on_floor() else 9.0
	body.velocity.x=move_toward(body.velocity.x,dir.x*speed,accel*dt)
	body.velocity.z=move_toward(body.velocity.z,dir.z*speed,accel*dt)
	if not body.is_on_floor(): body.velocity.y-=19.2*dt
	var fall_speed=-body.velocity.y
	var before=body.position
	body.move_and_slide()
	if body.is_on_floor() and fall_speed>3:
		combat.emit_noise("land","TIẾP ĐẤT",clampf(fall_speed*5,24,48),-9)
		step=0
	crawling=prone>0.8 and body.is_on_floor() and Vector2(body.velocity.x,body.velocity.z).length()>0.05
	if body.is_on_floor() and moving:
		step+=Vector2(body.position.x-before.x,body.position.z-before.z).length()
		var stride=0.49 if crawling else (1.74 if running else 1.1)
		if step>stride:
			step-=stride
			var level=0 if crawling else (1 if stance==1 or speed<2 else (3 if running else 2))
			var wet=survival and body.position.y<world.WATER
			var radius=[3.5,7.0,16.0,32.0][level]*(1.35 if wet else 1.0)
			combat.emit_noise("splash" if wet else "step",["BÒ","ĐI NHẸ","ĐI BỘ","CHẠY"][level],radius,[-28,-23,-16,-11][level])

func eye_height():
	return 1.68-0.433*crouch-1.238*prone

func update_camera(dt):
	var angle=clampf(pitch+kick+free_pitch,lerpf(-1.25,-0.22,prone) if absf(free_pitch)<0.01 else -1.25,1.25)
	var b=Basis.from_euler(Vector3(angle,yaw+free_yaw+sway,-lean*0.048))
	var anchor=body.position+Vector3.UP*eye_height()+body.basis.x*lean*0.28
	var back=lerpf(3.57-0.48*prone,1.11,ads)
	var shift=lerpf(0.83,0.46,ads)*shoulder
	var dest=anchor+b.z*back+b.x*shift+Vector3.UP*lerpf(0.24+0.31*prone,0.083,ads)
	dest=dest.lerp(anchor-b.z*0.1,1.0 if first_person else smoothstep(0,1,sight_blend))
	var hit=combat.ray(anchor,dest,1)
	if not hit.is_empty(): dest=hit.position+hit.normal*0.15
	dest.y=maxf(0.18,dest.y)
	camera.global_transform=Transform3D(b,dest)
	var zoom=[40.0,49.0,45.0][mini(2,gear.family(slot))]
	if gear.has("dot",slot): zoom=35.0
	if gear.has("2x",slot): zoom=rad_to_deg(2*atan(tan(deg_to_rad(32.5))/2))
	if gear.has("4x",slot): zoom=rad_to_deg(2*atan(tan(deg_to_rad(32.5))/4))
	if gear.has("6x",slot): zoom=rad_to_deg(2*atan(tan(deg_to_rad(32.5))/6))
	zoom=lerpf(54.0,zoom,sight_blend)
	if steady: zoom*=0.85
	camera.fov=lerpf(camera.fov,lerpf(65.0+4*sprint_blend,zoom,ads),1-exp(-dt*24))
	var point=combat.ray(dest,dest-b.z*140)
	range_point=point.get("position",dest-b.z*140)

func spread():
	if steady or (aiming and body.is_on_floor()): return 0.0
	var s=0.007 if gear.family(slot)==Weapons.RIFLE else 0.009
	if moving: s+=0.012
	if gear.has("laser",slot): s*=lerpf(0.6,1.0,ads)
	if not body.is_on_floor(): s+=0.043
	return (s*(1-0.25*crouch-0.42*prone)+kick*0.18)*(1-0.93*ads)

func fire():
	if slot==5:
		melee()
		return
	if slot>=3 or not gear.equipped(slot): return
	if ammo[slot]<=0:
		reload_weapon()
		burst=0
		if stock(slot)==0:
			cooldown=0.3
			combat.sound("click")
		return
	if gear.fire_modes[slot]==1 and burst==0: burst=3
	ammo[slot]-=1
	combat.shoot(slot)
	apply_recoil()
	var offset=maxf(-1.0/Engine.physics_ticks_per_second,cooldown) if continuous_trigger else 0.0
	cooldown=60.0/profile(slot).rpm+offset
	if burst>0:
		burst-=1
		if burst==0: cooldown=0.29

func apply_recoil():
	chain=mini(10,chain+1) if since_shot<0.26 else 1
	since_shot=0.0
	var strength=(1-0.31*ads)*(1-0.19*crouch-0.41*prone)
	var impulse=recoil(slot)*0.001
	var rise=impulse.y*strength*(1+0.046*(chain-1))
	kick=minf(kick+rise,0.17)
	var side=[0.4,-0.55,0.8,1.0,-0.7,-1.0][(chain-1)%6]
	sway=clampf(sway+side*randf_range(0.8,1.0)*impulse.x*strength,-0.05,0.05)

func _physics_process(dt):
	if initializing: return
	if in_menu:
		rig.pose(self,dt)
		return
	if hp<=0 or net.result!="" or net.returning: return
	if net.reconnecting and flight.phase=="ground":
		zone.update(dt)
		gear.drop.update(dt)
		return
	if online:
		flight.update(dt)
		if flight.phase!="ground":
			if flight.phase!="waiting":
				zone.update(dt)
				gear.drop.update(dt)
			hud.queue_redraw()
			return
	if paused:
		if online:
			if net.victory_left<=0: zone.update(dt)
			if hp<=0: return
			combat.update(dt)
			gear.drop.update(dt)
			if pin_out: update_throw(dt)
			boost=maxf(0,boost-dt)
			hud.queue_redraw()
		return
	if survival and net.victory_left<=0:
		zone.update(dt)
		if zone.won or hp<=0:
			hud.queue_redraw()
			return
	boost=maxf(0,boost-dt)
	note_time-=dt
	cooldown-=dt
	since_shot+=dt
	var recovery=1.38 if gear.has("stock",slot) else 1.0
	if since_shot>0.062:
		kick=move_toward(kick,0,dt*recovery*(0.078 if since_shot<0.16 and gear.family(slot)==Weapons.RIFLE else 0.31))
		sway=move_toward(sway,0,dt*0.03*recovery)
	if task!="":
		left-=dt
		if task=="melee" and not slash_hit and action_fraction()>=0.49:
			slash_hit=true
			combat.slash()
		if left<=0: finish()
	move_player(dt)
	update_camera(dt)
	rig.pose(self,dt)
	update_throw(dt)
	var trigger=pressed or burst>0 or (shooting and slot<3 and profile(slot).automatic and gear.fire_modes[slot]==0)
	if online and (net.down or net.rescue_peer!=""):
		rig.gun.visible=false
		rig.viewgun.visible=false
	if trigger and not net.down and net.rescue_peer=="" and not Input.is_key_pressed(KEY_ALT) and task=="" and cooldown<=0 and not primed: fire()
	continuous_trigger=trigger and task==""
	pressed=false
	combat.prediction(primed)
	combat.update(dt)
	gear.drop.update(dt)
	hud.queue_redraw()
