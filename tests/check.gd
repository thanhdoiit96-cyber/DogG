extends Node
var g
var errors=0
func frames(n):
	for i in n: await get_tree().physics_frame

func snap(label):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var path="res://.tools/"+label+".png"
	get_viewport().get_texture().get_image().save_png(path)

func key(code, down=true):
	var ev=InputEventKey.new()
	ev.keycode=code
	ev.pressed=down
	Input.parse_input_event(ev)

func tap(code):
	key(code)
	key(code,false)

func mouse(button,down):
	var ev=InputEventMouseButton.new()
	ev.button_index=button
	ev.pressed=down
	Input.parse_input_event(ev)

func check(value,what):
	if not value:
		errors+=1
		push_error(what)
	else: print("OK ",what)

func verify_knockout():
	var rig=g.rig
	var sk=rig.sk
	var dt=1.0/60.0
	# Start from prone. Being knocked down should not lift the player to a kneel.
	g.net.down=true
	var high=0.0
	for i in 60:
		rig.pose(g,dt)
		high=maxf(high,sk.get_bone_pose_position(0).y)
	check(high<0.36 and not rig.gun.visible and not rig.viewgun.visible,"knockout from prone")
	var knee=sk.get_bone_global_pose(12).origin
	check(knee.z>sk.get_bone_global_pose(15).origin.z+0.25,"injured leg trails behind")
	var velocity=g.body.velocity
	g.body.velocity=Vector3.FORWARD*0.78
	var reach=0.0
	var clearance=INF
	for i in 80:
		rig.pose(g,dt)
		var lead=sk.get_bone_global_pose(7).origin.z-sk.get_bone_global_pose(10).origin.z
		reach=maxf(reach,absf(lead))
		for joint in [6,7,9,10,12,13,15,16]:
			clearance=minf(clearance,sk.get_bone_global_pose(joint).origin.y)
	check(reach>0.26 and clearance>0,"wounded crawl reaches forward above ground")
	g.body.velocity=velocity
	g.net.down=false
	for i in 20: rig.pose(g,dt)
	check(not rig.wounded and rig.gun.visible and sk.get_bone_pose_position(0).y<0.2,"return to normal pose after rescue")

func run(game):
	g=game
	seed(123)
	if "--valley" in OS.get_cmdline_user_args():
		await verify_valley()
		print("VALLEY errors=",errors)
		get_tree().quit(errors)
		return
	if "--range" in OS.get_cmdline_user_args():
		await verify_range()
		print("RANGE errors=",errors)
		get_tree().quit(errors)
		return
	if "--models" in OS.get_cmdline_user_args():
		await verify_models()
		print("MODELS errors=",errors)
		get_tree().quit(errors)
		return
	if "--loot" in OS.get_cmdline_user_args():
		await verify_loot()
		print("LOOT errors=",errors)
		get_tree().quit(errors)
		return
	if "--loadout" in OS.get_cmdline_user_args():
		await verify_gear()
		print("GEAR errors=",errors)
		get_tree().quit(errors)
		return
	if "--poses" in OS.get_cmdline_user_args():
		await frames(6)
		for side in [KEY_Q,KEY_E]:
			key(side)
			await frames(22)
			await snap("lean_"+str(side))
			mouse(2,true)
			await frames(18)
			await snap("peek_"+str(side))
			mouse(2,false)
			key(side,false)
			await frames(12)
		tap(KEY_Z)
		await frames(34)
		g.pitch=-0.94
		g.free_yaw=1.65
		g.free_pitch=0.06
		key(KEY_ALT)
		await frames(4)
		await snap("floor")
		get_tree().quit()
		return
	await frames(10)
	await snap("start")
	check(g.body.is_on_floor(),"spawn")
	check(g.rig.sk.get_bone_count()==17 and g.rig.sk.has_node("SecurityGuard"),"guard skeleton")
	tap(KEY_C)
	await frames(17)
	await snap("low")
	key(KEY_ALT)
	g.free_yaw=1.55
	g.free_pitch=-0.18
	await frames(3)
	await snap("low_side")
	tap(KEY_Z)
	await frames(19)
	await snap("flat_side")
	key(KEY_W)
	await frames(13)
	var foot=g.rig.sk.get_bone_global_pose(13).origin
	var hand=g.rig.sk.get_bone_global_pose(7).origin
	await snap("crawl_side")
	await frames(27)
	await snap("crawl_other")
	check(g.crawling and g.body.position.z<3.53,"forward crawl")
	check(foot.distance_to(g.rig.sk.get_bone_global_pose(13).origin)>0.09,"alternating knees")
	check(hand.distance_to(g.rig.sk.get_bone_global_pose(7).origin)>0.1,"forearm reach")
	key(KEY_ALT,false)
	await frames(22)
	await snap("crawl")
	key(KEY_W,false)
	key(KEY_D)
	await frames(21)
	check(g.body.position.x>0.16,"lateral crawl")
	key(KEY_D,false)
	key(KEY_S)
	var z0=g.body.position.z
	await frames(19)
	check(g.body.position.z>z0+0.1,"reverse crawl")
	key(KEY_S,false)
	await frames(12)
	check(not g.crawling and g.prone>0.99 and g.capsule.height<0.65,"stop in prone")
	await snap("flat")
	verify_knockout()
	mouse(2,true)
	await frames(15)
	await snap("flat_ads")
	mouse(1,true)
	await frames(3)
	mouse(1,false)
	mouse(2,false)
	check(g.ammo[0]<30,"prone fire")
	tap(KEY_C)
	await frames(19)
	check(g.crouch>0.99 and g.prone<0.01,"prone to crouch")
	key(KEY_W)
	await frames(19)
	check(g.body.velocity.length()>1.8 and g.crouch>0.99,"crouch walk")
	key(KEY_W,false)
	tap(KEY_SPACE)
	await frames(15)
	check(g.posture==0.0,"stand from crouch")
	g.reset()
	g.body.position=Vector3(-2.6,0,-4.74)
	await frames(4)
	tap(KEY_Z)
	await frames(6)
	check(g.stance==0,"blocked prone near cover")
	g.body.position=Vector3(-2.6,0,-1.61)
	await frames(4)
	tap(KEY_Z)
	await frames(32)
	key(KEY_W)
	await frames(78)
	key(KEY_W,false)
	await frames(10)
	check(g.stance==2 and g.body.position.z> -2.55 and not g.crawling,"crawl stops at crate")
	g.reset()
	await frames(6)
	mouse(2,true)
	await frames(17)
	await snap("ads")
	print("aim ",g.range_point)
	mouse(1,true)
	await frames(26)
	mouse(1,false)
	mouse(2,false)
	await frames(3)
	check(g.ammo[0]<30,"automatic fire")
	check(g.combat.kills>0,"aim and knock down")
	tap(KEY_R)
	await frames(8)
	check(g.task=="reload","reload started")
	tap(KEY_C)
	await frames(18)
	await snap("crouch")
	check(g.crouch>0.95,"crouch")
	tap(KEY_Z)
	await frames(21)
	await snap("prone")
	check(g.prone>0.95,"prone")
	tap(KEY_Z)
	await frames(70)
	check(g.ammo[0]==30,"reloaded")
	tap(KEY_F1)
	await frames(3)
	await snap("help")
	tap(KEY_F1)
	key(KEY_SHIFT)
	key(KEY_W)
	await frames(20)
	check(g.body.position.z<3.0 and g.stamina<100,"sprint")
	tap(KEY_SPACE)
	await frames(13)
	check(g.body.position.y>0.45,"jump")
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await frames(55)
	g.reset()
	await frames(3)
	g.body.position=Vector3(-2.6,0,-2.31)
	await frames(3)
	tap(KEY_SPACE)
	await frames(8)
	check(g.task=="vault","vault initiated")
	await frames(40)
	check(g.body.position.z< -4.4,"vault landing")
	g.reset()
	await frames(3)
	tap(KEY_2)
	await frames(21)
	check(g.slot==1,"shotgun")
	tap(KEY_V)
	await frames(4)
	await snap("fps")
	tap(KEY_V)
	tap(KEY_G)
	await frames(21)
	mouse(1,true)
	await frames(13)
	await snap("grenade")
	mouse(1,false)
	await frames(3)
	check(g.combat.grenades.is_empty() and g.task=="throw","throw windup before release")
	await frames(12)
	check(g.combat.grenades.size()==1,"grenade thrown")
	await frames(36)
	tap(KEY_G)
	await frames(23)
	mouse(1,true)
	await frames(3)
	mouse(1,false)
	await frames(105)
	check(g.combat.smoke.size()==1,"smoke")
	await frames(75)
	check(g.combat.grenades.is_empty(),"detonation")
	g.combat.hurt(Vector3.ONE,40)
	tap(KEY_H)
	await frames(153)
	check(g.hp==100 and g.kits==2,"heal")
	tap(KEY_F2)
	await frames(280)
	check(g.hp<100,"return fire")
	g.combat.hurt(Vector3.ONE,100)
	await frames(2)
	check(g.hp==0,"down")
	tap(KEY_F5)
	await frames(3)
	check(g.hp==100,"restart")
	tap(KEY_B)
	await frames(3)
	mouse(1,true)
	await frames(3)
	mouse(1,false)
	await frames(27)
	check(g.ammo[0]==27,"burst mode")
	tap(KEY_B)
	await frames(4)
	mouse(1,true)
	await frames(21)
	mouse(1,false)
	check(g.ammo[0]==26,"single shot")
	key(KEY_E)
	await frames(15)
	check(g.lean>0.95,"lean")
	key(KEY_E,false)
	tap(KEY_V)
	mouse(2,true)
	key(KEY_SHIFT)
	await frames(20)
	await snap("scope")
	check(g.steady and g.ads>0.99,"breath control")
	key(KEY_SHIFT,false)
	mouse(2,false)
	g.body.position=g.world.supply+Vector3.BACK*1.6
	g.kits=0
	tap(KEY_F)
	await frames(4)
	check(g.kits==3,"supply")
	g.reset()
	g.body.position=Vector3(0.63,0,-9.6)
	await frames(6)
	tap(KEY_M)
	await frames(4)
	check(g.combat.kills==0 and g.rig.selected==5,"windup with melee model")
	await frames(18)
	check(g.combat.kills==1,"melee")
	await frames(18)
	check(g.rig.selected==g.slot,"restore after quick slash")
	g.reset()
	g.free_yaw=PI*0.53
	key(KEY_ALT)
	await frames(5)
	await snap("side")
	key(KEY_ALT,false)
	g.reset()
	tap(KEY_3)
	await frames(21)
	check(g.slot==2,"revolver")
	tap(KEY_T)
	await frames(2)
	check(g.shoulder==-1,"shoulder switch")
	tap(KEY_X)
	await frames(22)
	check(g.slot==5,"melee slot")
	tap(KEY_G)
	await frames(22)
	mouse(1,true)
	await frames(4)
	mouse(2,true)
	await frames(3)
	mouse(2,false)
	mouse(1,false)
	check(not g.primed and g.reserve[3]==4,"cancel grenade")
	tap(KEY_F1)
	await frames(4)
	check(g.paused,"pause")
	await frames(36)
	print("COMPLETE errors=",errors)
	get_tree().quit(errors)

func verify_models():
	var k=g.gear
	var kit=k.models
	var count=0
	await frames(8)
	await snap("kit_start")
	for id in kit.VARIANTS:
		for i in kit.VARIANTS[id].size():
			var name=kit.key(id,i)
			var mesh=load("res://field_models/"+name+".res")
			check(mesh and mesh.get_aabb().has_volume() and ResourceLoader.exists("res://thumbs/"+name+".png"),name)
			if id in kit.HELD:
				kit.choices[id]=i
				g.slot=kit.HELD.find(id)
				if g.slot<3: k.guns[g.slot]=name
				g.rig.selected=-1
				g.rig.equip(g.slot)
				for root in [g.rig.gun,g.rig.viewgun]:
					check(root.get_node(name).mesh==mesh,"equipped "+name)
			count+=1
	check(count==63,"selection count")
	kit.choices.clear()
	k.guns=["gun0","gun1","gun2"]
	g.reset()
	await frames(6)
	tap(KEY_F3)
	await frames(4)
	check(g.paused and g.hud.gallery_open,"gallery opens")
	await snap("models")
	if DisplayServer.get_name()!="headless":
		for i in 5:
			await RenderingServer.frame_post_draw
			var pos=g.hud.cards[i*15].get_center()
			var event=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
			event.position=pos
			event.pressed=true
			g._input(event)
			var pair=g.hud.entries[i*15]
			var changed=kit.key(pair[0],pair[1]) in k.guns if pair[0] in kit.SUFFIX else kit.choices.get(pair[0])==pair[1]
			check(changed,"page "+str(i))
			tap(KEY_RIGHT)
			await frames(4)
		check(g.hud.page==0,"gallery wraps")
	tap(KEY_ESCAPE)
	await frames(3)
	check(not g.paused and not g.hud.gallery_open,"gallery closes")
	kit.choices.clear()
	k.guns=["gun0","gun1","gun2"]
	g.reset()
	await frames(4)
	g.first_person=true
	await frames(4)
	await snap("kit_fps")
	g.first_person=false
	for item in ["pack1","heavy","plate","4x","silencer","grip","large","stock"]:
		k.attach(item,0)
	await frames(5)
	var stock=g.rig.gun.get_node("stock")
	check((stock.transform*stock.get_aabb()).position.z < -0.20,"stock extends behind grip")
	await snap("kit_armor")
	key(KEY_ALT)
	g.free_yaw=1.50
	g.free_pitch=-0.08
	await frames(4)
	await snap("kit_side")
	key(KEY_ALT,false)
	g.free_yaw=0
	g.free_pitch=0
	g.first_person=true
	await frames(4)
	await snap("kit_scope")
	k.toggle()
	await frames(4)
	await snap("kit_bag")
	tap(KEY_F3)
	await frames(4)
	tap(KEY_F3)
	await frames(4)
	check(g.paused and k.open and not g.hud.gallery_open,"return to inventory")
	k.toggle()
	check(g.rig.barrel.position.z>0.61,"silencer extends muzzle")
	k.discard("ammo3")
	check(k.ground[k.stacks.keys()[0]].has_node("ammo3"),"dropped grenade mesh")

func reveal(id):
	var headless=DisplayServer.get_name()=="headless"
	if headless: await frames(2)
	else: await RenderingServer.frame_post_draw
	if g.hud.buttons.has(id): return
	var column=0 if id in g.gear.nearby() else 1
	var values=g.gear.nearby() if column==0 else g.hud.bag_rows()
	var ev=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_WHEEL_UP if values.find(id)<g.hud.scrolls[column] else MOUSE_BUTTON_WHEEL_DOWN
	ev.pressed=true
	ev.position=g.hud.regions[column].get_center()
	for step in values.size():
		g._input(ev)
		if headless: await frames(2)
		else: await RenderingServer.frame_post_draw
		if g.hud.buttons.has(id): return

func click_item(id):
	if DisplayServer.get_name()=="headless":
		if id=="drink":
			g.gear.toggle()
			g.drink_energy()
		else: g.gear.use_item(id)
		return
	await reveal(id)
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=g.hud.buttons[id].get_center()
	event.pressed=true
	g._input(event)
	await frames(2)
	event.pressed=false
	g._input(event)
	await frames(2)

func verify_gear():
	await frames(8)
	await snap("rack")
	tap(KEY_TAB)
	await frames(5)
	check(g.gear.open and g.paused,"gear opens")
	await click_item("heavy")
	check(g.gear.bag.has("heavy") and g.gear.loose().is_empty(),"wear on pickup")
	check(g.gear.armor.get("head")=="heavy","wear helmet")
	await click_item("heavy")
	check(not g.gear.armor.has("head"),"take off helmet")
	for item in g.gear.nearby():
		if item not in ["helm","vest"]: await click_item(item)
	check(g.gear.bag.size()==14 and g.gear.armor.get("pack")=="pack1","individual rack pickups")
	for id in ["4x","silencer","grip","large","stock"]:
		await click_item(id)
	check(g.gear.armor.size()==3 and g.gear.mounts[0].size()==5,"equipped")
	check(g.gear.capacity(0)==40,"extended magazine")
	if DisplayServer.get_name()!="headless":
		await point_at(g.hud.buttons["4x"].get_center())
	await snap("inventory")
	tap(KEY_2)
	await frames(3)
	g.gear.attach("4x",1)
	check(g.gear.has("4x",0) and not g.gear.has("4x",1),"block incompatible scope")
	await click_item("choke")
	await click_item("fast")
	tap(KEY_3)
	await frames(3)
	await click_item("laser")
	await click_item("dot")
	check(g.gear.has("laser",2) and g.gear.has("choke",1),"independent loadouts")
	tap(KEY_TAB)
	await frames(6)
	await snap("armored")
	check(g.rig.headgear.get_child_count()>0 and g.rig.armor.get_child_count()>0,"armor meshes")
	g.combat.hurt(Vector3.ZERO,20,true)
	check(g.hp==90 and g.gear.life.heavy==95 and g.gear.life.plate==155,"head protection")
	g.combat.hurt(Vector3.ZERO,20)
	check(g.hp==79 and g.gear.life.plate==135,"body protection")
	g.gear.life.plate=1
	g.combat.hurt(Vector3.ZERO,10)
	check(not g.gear.armor.has("body") and g.hp==70,"armor breaks")
	g.gear.pickup("plate")
	g.gear.use_item("vest")
	mouse(2,true)
	await frames(2)
	mouse(2,false)
	await frames(26)
	check(g.camera.fov<20,"4x zoom")
	await snap("optic")
	mouse(2,false)
	tap(KEY_R)
	await frames(111)
	check(g.ammo[0]==40 and g.reserve[0]==140,"reload extended")
	g.gear.selected=0
	g.gear.use_item("large")
	check(g.ammo[0]==30 and g.reserve[0]==150,"detach without losing rounds")
	g.gear.use_item("large")
	tap(KEY_Z)
	await frames(33)
	g.pitch=-1.06
	key(KEY_ALT)
	g.free_yaw=1.55
	g.free_pitch=0.05
	await frames(7)
	await snap("guard_ground")
	key(KEY_ALT,false)
	for gun in 3:
		g.slot=gun
		g.rig.equip(gun)
		for first in [false,true]:
			g.first_person=first
			for tilt in [-1.05,-0.15,0.0,0.68]:
				g.pitch=tilt
				await frames(3)
				var mesh=g.rig.viewgun if first else g.rig.gun
				var floor_y=INF
				for m in mesh.get_children():
					if m is MeshInstance3D: floor_y=minf(floor_y,(m.global_transform*m.get_aabb()).position.y)
				check(floor_y>0.0,"clearance %s %s %s" % [gun,first,tilt])
	g.reset()
	await frames(4)
	g.combat.shoot(0)
	check(g.combat.bullets.size()==1 and g.combat.targets[0].hp==100,"projectile travel time")
	var shot=g.combat.bullets[0]
	var start=shot.p
	var launch=shot.v
	g.combat.move_bullets(0.05)
	check(absf((start+launch*0.05-shot.p).y-0.0125)<0.0001,"gravity")
	await frames(12)
	check(g.combat.bullets.is_empty() and g.combat.last_drop>0.03,"impact after fall")
	g.apply_recoil()
	var rise=g.kick
	g.apply_recoil()
	check(g.kick>rise*2,"automatic climb")
	g.gear.pickup("brake")
	g.gear.pickup("grip")
	g.gear.use_item("brake")
	g.gear.use_item("grip")
	g.kick=0
	g.since_shot=1
	g.apply_recoil()
	check(g.kick<rise*0.6,"reduced recoil")
	await frames(46)
	check(g.kick==0 and g.sway==0,"recovery")

func point_at(pos):
	var ev=InputEventMouseMotion.new()
	ev.position=pos
	g._input(ev)
	await frames(2)

func drag_item(id,to,shot="",cancel=false):
	await reveal(id)
	if not g.hud.buttons.has(id):
		check(false,"missing widget "+str(id))
		return
	var ev=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=true
	ev.position=g.hud.buttons[id].get_center()
	g._input(ev)
	await point_at(to)
	if shot!="": await snap(shot)
	if cancel:
		ev.button_index=MOUSE_BUTTON_RIGHT
		g._input(ev)
		ev.button_index=MOUSE_BUTTON_LEFT
	ev.position=to
	ev.pressed=false
	g._input(ev)
	await frames(3)

func verify_loot():
	var k=g.gear
	await frames(8)
	var flight=k.drop
	check(flight.phase=="waiting" and flight.stock.is_empty(),"no loot before flight")
	tap(KEY_F)
	await frames(3)
	check(k.bag.size()==1 and k.rack.size()==15 and k.armor.get("pack")=="pack1","one item per F outside inventory")
	g.reset()
	await frames(5)
	tap(KEY_TAB)
	await frames(5)
	await snap("nearby")
	var ui=g.hud
	check(ui.targets[0].end.y<ui.targets[1].position.y and ui.targets[1].end.y<ui.targets[2].position.y,"primary guns above sidearm")
	check(ui.targets.bag.end.x<ui.targets[0].position.x and ui.targets.ground.end.x<ui.targets.bag.position.x,"loot then backpack then weapons")
	check(ui.buttons.has("ammo0") and ui.stock_count("ammo0")==150 and ui.stock_count("ammo1")==42 and ui.stock_count("ammo2")==48,"three reserve rows")
	check(ui.buttons.has("kits") and ui.stock_count("kits")==g.kits and not ui.buttons.has("items") and not ui.buttons.has("collect"),"one list, no collect button")
	var outside=Vector2(6,ui.targets.bag.get_center().y)
	await drag_item("ammo0",outside,"",true)
	check(k.stacks.is_empty() and g.reserve[0]==150,"right click cancels discard")
	await drag_item("ammo0",outside,"discard")
	check(g.reserve[0]==0 and not ui.bag_rows().has("ammo0") and k.stacks.size()==1,"drop reserve stack outside")
	var pile=k.nearby().front()
	check(k.kind(pile)=="ammo0" and k.stock_count(pile)==150,"pile retains full quantity")
	await drag_item(pile,ui.targets.bag.get_center())
	check(g.reserve[0]==150 and k.stacks.is_empty(),"recover stack with drag")
	await point_at(ui.buttons.helm.get_center())
	tap(KEY_F)
	await frames(4)
	check(k.bag.size()==1 and k.bag.has("helm") and k.rack.size()==15,"F only picks hovered item")
	await drag_item("helm",outside)
	check(k.ground.has("helm") and not k.bag.has("helm"),"discard carried gear outside")
	await click_item("helm")
	check(k.bag.size()==1 and not k.ground.has("helm"),"click one nearby item")
	await drag_item("helm",ui.targets.discard.get_center())
	check(k.ground.has("helm") and k.bag.is_empty(),"explicit discard zone")
	for id in k.ITEMS.keys()+k.RESERVES+["gun0","gun1","gun2"]:
		var path=ui.thumbnail_path({"rounds":"ammo0","kits":"aid","ammo5":"ammo0","ammo6":"ammo1"}.get(id,id))
		check(ResourceLoader.exists(path),"thumbnail "+id)
	check(k.limit_space()==18,"base capacity")
	k.pickup("plate")
	check(k.pickup("vest") and "plate" in k.ground and not k.bag.has("plate"),"vest replaces plate without storing spare")
	k.pickup("plate")
	k.detach("plate",true)
	check(k.ground.has("plate") and not k.bag.has("plate"),"drop into world")
	k.pickup("plate")
	check(not k.ground.has("plate") and k.bag.has("plate"),"retrieve from ground")
	await drag_item("pack1",g.hud.targets.wear.get_center())
	check(k.limit_space()==72 and k.armor.pack=="pack1","drag pack onto guard")
	await drag_item("heavy",g.hud.targets.bag.get_center())
	check(k.bag.has("heavy") and k.owner("heavy")==3,"drag helmet into bag equips it")
	await drag_item("vest",g.hud.targets.wear.get_center())
	await drag_item("plate",g.hud.targets.wear.get_center())
	check(k.armor.body=="plate","drag armor")
	await drag_item("4x",g.hud.targets[1].get_center())
	check("4x" in k.nearby() and k.owner("4x")==-1,"incompatible drop leaves item in place")
	await drag_item("4x",g.hud.targets[0].get_center(),"dragging")
	check(k.has("4x",0),"attach from loot")
	await drag_item("4x",g.hud.targets[1].get_center())
	check(k.has("4x",0) and not k.ground.has("4x"),"incompatible mount never discards")
	await reveal("choke")
	await drag_item(1,g.hud.buttons.choke.get_center())
	check(k.has("choke",1),"weapon onto attachment")
	await drag_item("dot",g.hud.targets[2].get_center())
	await drag_item("dot",g.hud.targets[1].get_center())
	check(not k.has("dot",2) and k.has("dot",1),"transfer across weapons")
	await drag_item("dot",g.hud.targets.bag.get_center())
	check(k.owner("dot")==-1,"remove accessory")
	await drag_item("dot",g.hud.targets.ground.get_center())
	check("dot" in k.ground,"throw on ground via drag")
	k.selected=0
	await reveal("2x")
	await point_at(g.hud.buttons["2x"].get_center())
	await snap("compare")
	await point_at(g.hud.buttons[1].get_center())
	await snap("weapon_stats")
	check(k.compare("2x","4x",0)[0].slice(1,3)==[4,2],"compare optics")
	check(k.compare("titan","plate",0)[0].slice(1,3)==[46,60],"compare damage reduction")
	for item in k.nearby():
		if not k.wearable(item): await click_item(item)
	check(not k.detach("pack1") and k.armor.pack=="pack1","block overloaded pack removal")
	tap(KEY_TAB)
	await frames(4)
	g.body.position=Vector3(-1.8,0,0.45)
	await frames(3)
	tap(KEY_F)
	await frames(6)
	check(k.armor.pack=="pack2" and k.limit_space()==96 and "pack1" in k.ground and not k.bag.has("pack1"),"ground pack upgrade")
	flight.timer=0
	await frames(5)
	check(flight.phase=="falling" and flight.stock.is_empty(),"airborne unavailable")
	g.body.position=g.SPAWN
	g.yaw=0.39
	g.pitch=0.28
	flight.timer=2.7
	await frames(5)
	await snap("parachute")
	flight.timer=0.03
	g.pitch=-0.04
	await frames(24)
	check(flight.phase=="landed" and flight.stock.size()==5 and not flight.near(),"land and restrict by distance")
	await snap("landed")
	g.body.position=flight.position+Vector3.BACK*1.69
	await frames(6)
	tap(KEY_TAB)
	await frames(5)
	await point_at(g.hud.buttons.titan.get_center())
	check(ui.buttons.has("rounds") and ui.stock_count("rounds")==60,"ammo bundle visible")
	await snap("treasure")
	check(k.armor.head=="heavy","helmet kept on travel")
	await drag_item("silencer",ui.targets[0].get_center())
	await drag_item("large",ui.targets[0].get_center())
	await drag_item("dot",ui.targets[2].get_center())
	await drag_item("laser",ui.targets[2].get_center())
	check(k.has("laser",2) and k.has("dot",2) and k.has("large",0),"fit sidearm and rifle independently")
	await reveal("ammo0")
	tap(KEY_1)
	await frames(3)
	await point_at(ui.buttons.titan.get_center())
	await snap("armory")
	await drag_item("pack3",g.hud.targets.wear.get_center())
	await drag_item("6x",g.hud.targets[0].get_center())
	check(k.armor.pack=="pack3" and k.limit_space()==128 and k.has("6x",0) and k.owner("4x")==-1,"rare gear swap")
	await click_item("titan")
	check(flight.stock.size()==2 and k.armor.body=="titan" and k.ground.has("plate") and "plate" not in k.bag,"one crate pickup swaps armor")
	await click_item("rounds")
	await click_item("rounds")
	check(g.reserve[0]==210 and not k.bag.has("rounds"),"open ammo pack through UI")
	await click_item("aid")
	await click_item("aid")
	await reveal("ammo0")
	await point_at(ui.buttons.ammo0.get_center())
	check(ui.stock_count("ammo0")==210 and ui.stock_count("kits")==5,"live stack counts")
	await snap("reserves")
	check(g.reserve[0]==210 and g.kits==5 and flight.stock.is_empty(),"apply loot consumables once")
	tap(KEY_TAB)
	await frames(6)
	check(flight.phase=="waiting" and not flight.visible,"schedule next crate")
	flight.timer=0
	await frames(3)
	flight.timer=0.02
	await frames(5)
	check(flight.phase=="landed" and flight.stock==["aid","rounds"],"resupply without duplicating equipment")
	g.reset()
	await frames(5)
	check(k.limit_space()==18 and k.bag.is_empty() and k.ground.size()==1 and k.rack.size()==16,"reset restores unique stock")

func verify_range():
	await frames(6)
	var kit=g.gear
	for slot in 3:
		var id=kit.models.HELD[slot]
		for i in kit.models.VARIANTS[id].size():
			kit.change_model(id,i)
			var p=g.profile(slot)
			check(p.rpm>0 and p.damage[0]>p.damage[1] and p.damage[1]>p.damage[2] and p.vertical>0 and p.horizontal>0 and p.caliber!="","profile "+p.name)
			check(g.ammo[slot]==p.capacity,"active capacity "+p.name)
		kit.change_model(id,0)
	check(g.reserve==g.RESERVE,"changing guns conserves every caliber")
	kit.change_model("gun0",7)
	check(g.stock(0)==g.stock(2) and g.stock(0)==18 and g.reserve[0]==180,"SMG and revolver share 9 mm")
	g.ammo[0]-=3
	g.reload_weapon()
	g.finish()
	check(g.stock(2)==15,"shared pool after reload")
	kit.change_model("gun0",1)
	check(g.stock(0)==60 and g.stock(2)==45,"change to 7.62 preserves 9 mm")
	kit.change_model("gun0",0)
	g.reset()
	await frames(6)
	for test in [[0,1.58,0],[0,0.99,1],[0.40,1.14,2],[0.18,0.23,2]]:
		var target=g.combat.targets[0]
		var point=target.root.to_global(Vector3(test[0],test[1],0))
		var hit=g.combat.ray(point+Vector3.BACK,point-Vector3.BACK,2)
		check(not hit.is_empty() and hit.collider.get_meta("zone")==test[2],"zone "+str(test))
		target.hp=100
		if not hit.is_empty(): g.combat.impact(hit,g.profile(0).damage,{})
		check(target.hp==100-g.profile(0).damage[test[2]],"damage "+str(test))
	g.reset()
	await frames(4)
	kit.attach("4x",0)
	mouse(2,true)
	await frames(24)
	check(not g.sighted and g.aiming and g.camera.fov>50 and g.spread()==0,"shoulder holds center with optic")
	await snap("shoulder")
	g.combat.shoot(0)
	var projectile=g.combat.bullets.back()
	check(projectile.v.normalized().dot(projectile.p.direction_to(g.range_point))>0.99999,"shot toward cursor")
	mouse(2,false)
	await frames(14)
	check(not g.aiming and not g.sighted,"release hold returns hip")
	for id in ["4x","dot","2x"]:
		if not kit.has(id,0): kit.attach(id,0)
		mouse(2,true)
		await frames(3)
		mouse(2,false)
		await frames(25)
		check(g.sighted and g.rig.viewgun.visible and not g.rig.model.visible,"tap sight "+id)
		await snap("sight_"+id)
		mouse(2,true)
		await frames(2)
		mouse(2,false)
		await frames(12)
		check(not g.sighted and not g.aiming,"tap exits sight "+id)
	g.reset()
	await frames(5)
	mouse(1,true)
	await frames(60)
	mouse(1,false)
	await frames(2)
	check(g.combat.shots in [10,11],"650 rpm sustained auto")
	g.reset()
	tap(KEY_4)
	await frames(25)
	mouse(1,true)
	await frames(21)
	check(g.primed and not g.pin_out and g.cooking==0,"unarmed preparation")
	tap(KEY_R)
	await frames(10)
	await snap("pin")
	await frames(49)
	mouse(2,true)
	mouse(2,false)
	await frames(3)
	check(g.pin_out and g.primed and g.cooking>0.9,"pulled pin cannot be canceled")
	await snap("cooking")
	var old=g.rig.gun.global_position
	mouse(1,false)
	await frames(8)
	await snap("throw")
	check(g.task=="throw" and g.rig.gun.global_position.distance_to(old)>0.14,"animated arm winds forward")
	await frames(8)
	check(g.combat.grenades.size()==1 and not g.rig.gun.visible and g.reserve[3]==3,"single hand release")
	check(g.combat.grenades[0].ttl<2.4 and g.combat.grenades[0].ttl>2.0,"shortened fuse")
	await frames(150)
	check(g.combat.grenades.is_empty(),"cooked explosion")
	g.reset()
	tap(KEY_4)
	await frames(23)
	mouse(1,true)
	await frames(7)
	tap(KEY_R)
	await frames(216)
	check(g.hp==0 and g.reserve[3]==3 and not g.pin_out and g.combat.grenades.is_empty(),"fuse expires in hand")
	mouse(1,false)
	g.reset()
	await frames(6)
	g.combat.explode(g.body.position+Vector3.FORWARD*8,4)
	g.combat.update(12.0)
	check(g.combat.smoke.size()==1 and g.combat.smoke[0].node.scale.x>0.9,"smoke stays dense after 12 seconds")
	await snap("long_smoke")
	g.combat.update(18.1)
	check(g.combat.smoke.is_empty(),"smoke clears after 30 seconds")
	g.reset()
	await frames(5)
	tap(KEY_V)
	tap(KEY_4)
	await frames(25)
	mouse(1,true)
	await frames(18)
	await snap("ready_fps")
	tap(KEY_R)
	await frames(10)
	await snap("pin_fps")
	mouse(1,false)
	await frames(16)
	check(g.rig.viewgun.visible and not g.rig.viewgun.get_node("ammo3").visible,"only hand remains after first-person release")
	await snap("release_fps")
func verify_enemy_loot():
	var k=g.gear
	var pos=g.net.xyz(g.body.position)
	k.add_crate({"id":"a","pos":pos,"name":"Rival","items":[
		{"key":"a1","item":"gun0_02","ammo":11,"mode":1,"mounts":{"optic":"dot"}},
		{"key":"a2","item":"ammo0","count":12},
		{"key":"a3","item":"drink","count":1}]})
	k.add_crate({"id":"b","pos":pos,"name":"Other","items":[{"key":"b1","item":"kits","count":1}]})
	tap(KEY_F)
	await frames(5)
	check(k.open and k.loot_source in ["a","b"],"F opens crate with a full loadout")
	if not k.open: return
	var source=k.loot_source
	check(k.visible_loot()==k.crates[source].stock,"one enemy per list")
	tap(KEY_Q)
	await frames(4)
	check(k.loot_source!=source,"switch source")
	for i in 2:
		if k.loot_source=="a": break
		tap(KEY_Q)
		await frames(4)
	await click_item("a1")
	check("a1" in k.visible_loot() and k.family(0)==1 and k.family(1)==1,"no automatic crate swap")
	await drag_item("a1",g.hud.targets[1].get_center())
	check(k.guns[1]=="gun0_02" and k.has("dot",1) and k.fire_modes[1]==1 and g.ammo[1]==11,"choose exact replacement and recover gun state")
	check(k.ground.keys().any(func(id): return k.kind(id)=="gun1_01" and k.finds[id].ammo==5),"old shotgun recoverable")
	for item in ["ammo0","ammo1","ammo2","kits"]:
		check(k.pickup(k.stash(item,g.body.position,1)),"stack slot "+item)
	check(k.used()==4 and k.limit_space()==4,"four initial slots")
	check(k.pickup("a2") and g.reserve[0]==13 and k.used()==4,"merge matching stack at capacity")
	check(not k.pickup("a3") and "a3" in k.visible_loot(),"leave overflow in opponent crate")
	check(k.pickup(k.stash("pack1",g.body.position)) and k.limit_space()==8 and k.pickup("a3"),"pack enables pickup")
	check(not k.detach("pack1") and k.used()==5,"cannot remove overloaded pack")
	check("a" not in k.crates and "b" in k.crates,"only empty crate disappears")
	tap(KEY_TAB)
	await frames(3)

func verify_valley():
	var w=g.world
	var k=g.gear
	var zone=g.zone
	await frames(15)
	check(w.grass_cells.values().filter(func(cell): return cell.visible).size() in range(1,10),"bounded visible grass cells")
	check(g.survival and g.body.is_on_floor() and g.slot==5,"spawn on terrain with melee")
	check(k.death_items()==[["melee",-1]] and k.used()==0 and g.ammo==[0,0,0],"spawn with pan only")
	check(w.spawns.size()==30 and w.caches.size()==130,"map density")
	var seen={}
	for id in k.ground:
		if k.is_weapon(id): seen[k.kind(id)]=true
	check(g.Weapons.PROFILE.size()==25 and seen.size()==20,"20 standard firearms distributed")
	for key in g.Weapons.AIRDROP:
		check(not seen.has(key) and g.Weapons.get_stats(key).damage[1]>=65,"airdrop only "+key)
	check(k.ground.keys().all(func(id): return k.kind(id) not in k.EXCLUSIVE),"no elite gear on ground")
	check(k.is_weapon(k.nearby().front()),"quick loot prioritizes first gun")
	for fx in ["rifle","sniper","pistol","shotgun","smg","suppressed"]:
		var wave=g.combat.sounds[fx]
		check(wave.mix_rate==44100 and wave.data.size()>36000,"gun sound "+fx)
	for p in w.spawns:
		var hit=g.combat.ray(p+Vector3.UP*2,p+Vector3.DOWN,1)
		check(not hit.is_empty() and absf(hit.position.y-p.y)<0.12,"safe spawn "+str(p))
	await snap("valley")
	for p in w.spawns:
		g.body.position=p
		var local=k.nearby()
		check(local.size()==7 and k.is_weapon(local.front()),"loot within reach "+str(p))
	g.body.position=w.spawns[0]
	tap(KEY_M)
	await frames(4)
	var click=InputEventMouseButton.new()
	click.position=zone.map_rect().get_center()+Vector2(155.5,0)
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	g._input(click)
	check(zone.expanded and zone.pins.get("solo",{}).get("point")==Vector2(300,0) and not g.shooting,"map coordinates and input lock")
	await snap("atlas")
	click.button_index=MOUSE_BUTTON_RIGHT
	g._input(click)
	check(zone.pins.is_empty() and not g.aiming,"remove pin")
	tap(KEY_M)
	await frames(4)
	var gun=""
	var dot=""
	for id in k.nearby():
		if k.is_weapon(id): gun=id
		elif k.kind(id)=="dot": dot=id
	check(gun!="" and dot!="","balanced starting loot")
	if gun=="": return
	tap(KEY_TAB)
	await frames(5)
	await snap("finds")
	await drag_item(gun,g.hud.targets[2].get_center())
	check(gun in k.ground,"wrong slot cancels")
	await drag_item(gun,g.hud.targets[1].get_center())
	check(g.slot==1 and k.guns[1]=="gun0","direct rifle to second slot")
	await drag_item(1,g.hud.targets[0].get_center())
	check(not k.equipped(1) and g.last_gun==0,"move to empty first slot")
	check(k.equipped(0) and g.slot==0 and g.profile(0).name=="M4A1" and g.ammo[0]==30,"equip loaded rifle")
	await drag_item(dot,g.hud.targets[0].get_center())
	check(k.has("dot",0),"attach ground optic")
	await snap("firstgun")
	await drag_item(0,g.hud.targets.discard.get_center())
	check(not k.equipped(0) and g.slot==5 and k.mounts[0].is_empty(),"discard weapon to melee")
	var d=""
	for id in k.nearby():
		if k.is_weapon(id): d=id
	check(d!="" and k.finds[d].ammo==30,"recoverable magazine")
	if d=="": return
	await click_item(d)
	check(g.slot==0 and g.ammo[0]==30,"pick back up")
	tap(KEY_TAB)
	await frames(5)
	g.ammo[0]-=4
	tap(KEY_B)
	await frames(3)
	var other=k.stash("gun0_01",g.body.position,17)
	check(k.pickup(other) and g.slot==1 and g.profile(1).name=="AK-12","auto fill second rifle")
	var scope=k.stash("4x",g.body.position)
	var mag=k.stash("large",g.body.position)
	check(k.attach(scope,1) and k.attach(mag,1) and k.capacity(1)==40,"rifle attachments in slot two")
	tap(KEY_TAB)
	await frames(4)
	var inventory_size=k.ground.size()
	await drag_item(1,g.hud.targets[0].get_center(),"swap")
	check(k.guns==["gun0_01","gun0",""] and g.ammo==[17,26,0],"swap rifle models and loaded rounds")
	check(k.has("4x",0) and k.has("large",0) and k.capacity(0)==40 and k.fire_modes[1]==1,"swap includes attachments and fire mode")
	check(g.slot==0 and g.last_gun==0 and k.selected==0 and k.ground.size()==inventory_size,"swap keeps held weapon and creates no drops")
	await snap("dual")
	await drag_item(0,g.hud.targets[2].get_center())
	check(g.slot==0 and k.guns[0]=="gun0_01","pistol slot protected")
	await drag_item(0,g.hud.targets[1].get_center(),"",true)
	check(k.guns[0]=="gun0_01","cancel drag")
	tap(KEY_TAB)
	await frames(5)
	tap(KEY_2)
	await frames(21)
	check(g.slot==1 and g.rig.gun.has_node("gun0"),"hotkey after swap")
	g.combat.shoot(1)
	check(g.combat.bullets.size()==1 and g.combat.detected_time>0,"rifle in second slot heard by receiver")
	await frames(3)
	await snap("detected")
	var quiet=k.stash("silencer",g.body.position)
	check(k.attach(quiet,1),"silencer compatible in second slot")
	g.combat.noise_time=0
	g.combat.shoot(1)
	check(is_equal_approx(g.combat.noise_radius,75.2),"suppressed rifle range")
	var cabin=w.spawns[0]+Vector3(1.65,1.5,-2)
	check(g.combat.loudness(cabin,cabin+Vector3.FORWARD*6,10)==0,"wall reduces noise detection")
	var first=k.stash("gun1",g.body.position,4)
	var second=k.stash("gun1_01",g.body.position,5)
	check(k.pickup(first,0) and k.pickup(second,1) and k.family(0)==1 and k.family(1)==1,"two shotguns")
	check(k.fits("choke",0) and not k.fits("4x",0) and not k.fits("4x",1),"shotgun attachment restrictions")
	check(k.nearby().any(func(id): return k.is_weapon(id) and k.finds[id].ammo==26),"swapped gun preserves ammo")
	tap(KEY_1)
	await frames(21)
	g.combat.bullets.clear()
	g.combat.shoot(0)
	check(g.combat.bullets.size()==9 and is_equal_approx(k.reload_time(0),2.2),"shotgun in first slot")
	await verify_enemy_loot()
	g.reset()
	check(k.crates.is_empty() and k.death_items()==[["melee",-1]],"match resets loot and inventory")
	g.body.position=w.spawns[0]
	await frames(6)
	await verify_outdoors()

	g.body.position=Vector3(168,3.48,0)
	g.yaw=PI*0.5
	await frames(10)
	check(g.body.is_on_floor(),"bridge deck")
	await snap("bridge")
	g.body.position=w.at(-97,-322)+Vector3.UP*0.1
	g.yaw=-1.8
	await frames(10)
	await snap("upland")
	g.paused=true
	g.hud.visible=false
	g.camera.position=Vector3(-110,78,90)
	g.camera.look_at(Vector3(-28,15,-40))
	await frames(2)
	await snap("vista")
	g.hud.visible=true
	g.paused=false
	g.body.position=w.spawns[0]
	g.yaw=0
	await frames(4)
	for i in zone.PHASES.size():
		check(zone.next_center.distance_to(zone.center)+zone.next_radius<=zone.radius+0.02,"nested zone "+str(i))
		zone.update(zone.clock)
		check(zone.moving,"zone starts "+str(i))
		var before=zone.radius
		zone.update(zone.clock*0.5)
		check(zone.radius<before and zone.radius>zone.next_radius,"interpolated zone "+str(i))
		g.body.position=w.at(zone.next_center.x,zone.next_center.y)
		g.hp=100
		zone.update(zone.clock)
	check(zone.won,"last circle survival")
	g.reset()
	await frames(5)
	check(k.ground.size()==710 and not zone.won and zone.phase==0 and g.slot==5,"new match resets loot")
	tap(KEY_F)
	await frames(3)
	check(g.slot<3 and k.equipped(g.slot),"quick loot from second location")
	k.drop.launch()
	g.body.position=w.spawns[0]
	k.drop.update(13.1)
	check(k.drop.phase=="landed","airdrop landing")
	for item in k.EXCLUSIVE:
		check(k.drop.stock.any(func(id): return k.kind(id)==item),"supply "+item)
	g.body.position=k.drop.landing+Vector3.BACK*1.8
	var rifle=k.drop.stock.front()
	check(k.pickup(rifle) and g.profile(g.slot).name=="AWM" and rifle not in k.finds,"airdrop rifle")
	var rounds=k.drop.stock.front()
	check(k.pickup(rounds) and g.stock(g.slot)==15 and rounds not in k.stacks,"airdrop ammunition")
	for id in k.drop.stock.duplicate():
		var item=k.kind(id)
		check(k.pickup(id) and item in k.bag,"take "+item+" from crate")
	check(k.armor.head=="heavy" and k.armor.body=="titan" and k.armor.pack=="pack3","elite armor")
	check(k.use_item("6x") and k.use_item("silencer"),"crate attachments")
	check(k.use_item("aid") and k.use_item("rounds"),"crate consumables")
	check(k.drop.stock.is_empty(),"empty survival crate")
	g.body.position=w.spawns[0]
	zone.center=Vector2(g.body.position.x,g.body.position.z-40)
	zone.radius=44
	zone.refresh_wall()
	g.yaw=PI
	await frames(5)
	await snap("bluewall")
	zone.radius=25
	zone.update(1.1)
	check(g.hp==99 and zone.outside,"outside damage")
	g.hp=1
	zone.update(1.0)
	check(g.hp==0,"outside elimination")

func verify_outdoors():
	var k=g.gear
	var c=g.combat
	var w=g.world
	var drink=""
	var bar=""
	for id in k.nearby():
		if k.is_melee(id): bar=id
		if k.kind(id)=="drink": drink=id
	check(drink!="" and bar!="" and w.receivers.size()==10,"beverage melee and sound stations")
	if drink=="" or bar=="": return
	tap(KEY_TAB)
	await frames(4)
	await click_item(bar)
	check(k.models.current("melee")=="crowbar" and g.rig.gun.has_node("crowbar"),"crowbar pickup")
	await click_item(drink)
	check(g.drinks==1,"energy drink pickup")
	await click_item("drink")
	await frames(5)
	check(g.task=="drink","start drinking from bag")
	g.cancel()
	check(g.drinks==1 and g.boost==0,"cancel drink preserves can")
	tap(KEY_Y)
	await frames(104)
	check(g.drinks==0 and g.boost>29,"consume one energy drink")
	g.body.position=w.spawns[1]
	await frames(4)
	for id in k.nearby():
		if k.is_melee(id): k.pickup(id)
	check(k.models.current("melee")=="axe" and g.rig.gun.has_node("axe"),"axe replaces crowbar")
	mouse(1,true)
	await frames(2)
	mouse(1,false)
	await frames(9)
	await snap("axe")
	await frames(10)
	check(g.slash_hit,"slash reaches impact")
	await frames(21)
	g.body.position=w.at(-48,65)+Vector3.UP*0.06
	g.yaw=0
	await frames(6)
	var p=g.body.position+Vector3.UP*1.5
	check(c.loudness(p,p+Vector3.FORWARD*3,16)>c.loudness(p,p+Vector3.FORWARD*12,16) and c.loudness(p,p+Vector3.FORWARD*20,16)==0,"distance attenuation and cutoff")
	key(KEY_SHIFT)
	key(KEY_W)
	await frames(26)
	check(g.body.velocity.length()>8.4 and c.noise_radius==32,"boosted sprint noise")
	await snap("sprint")
	g.boost=0.05
	await frames(12)
	check(g.boost==0 and g.body.velocity.length()<7.5,"boost expires")
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await frames(57)
	tap(KEY_SPACE)
	await frames(4)
	check(c.noise_name=="NHẢY","jump noise")
	await frames(40)
	check(c.noise_name=="TIẾP ĐẤT","landing noise")
