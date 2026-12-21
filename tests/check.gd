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

func run(game):
	g=game
	seed(123)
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
	await frames(3)
	check(g.combat.kills==1,"melee")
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
				g.rig.selected=-1
				g.rig.equip(g.slot)
				for root in [g.rig.gun,g.rig.viewgun]:
					check(root.get_node(name).mesh==mesh,"equipped "+name)
			count+=1
	check(count==70,"selection count")
	kit.choices.clear()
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
			check(kit.choices.get(pair[0])==pair[1],"page "+str(i))
			tap(KEY_RIGHT)
			await frames(4)
		check(g.hud.page==0,"gallery wraps")
	tap(KEY_ESCAPE)
	await frames(3)
	check(not g.paused and not g.hud.gallery_open,"gallery closes")
	kit.choices.clear()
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
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	if g.hud.buttons.has(id): return
	var column=0 if id in g.gear.nearby() else 1
	var values=g.gear.nearby() if column==0 else g.hud.bag_rows()
	var ev=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_WHEEL_UP if values.find(id)<g.hud.scrolls[column] else MOUSE_BUTTON_WHEEL_DOWN
	ev.pressed=true
	ev.position=g.hud.regions[column].get_center()
	for step in values.size():
		g._input(ev)
		await RenderingServer.frame_post_draw
		if g.hud.buttons.has(id): return

func click_item(id):
	if DisplayServer.get_name()=="headless":
		g.gear.use_item(id)
		return
	await reveal(id)
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=g.hud.buttons[id].get_center()
	event.pressed=true
	Input.parse_input_event(event)
	await frames(2)
	event.pressed=false
	Input.parse_input_event(event)
	await frames(2)

func verify_gear():
	await frames(8)
	await snap("rack")
	tap(KEY_TAB)
	await frames(5)
	check(g.gear.open and g.paused,"gear opens")
	await click_item("heavy")
	check(g.gear.bag.has("heavy") and g.gear.armor.is_empty(),"pick up")
	await click_item("heavy")
	check(g.gear.armor.get("head")=="heavy","wear helmet")
	await click_item("heavy")
	check(not g.gear.armor.has("head"),"take off helmet")
	for item in g.gear.nearby(): await click_item(item)
	check(g.gear.bag.size()==16 and g.gear.armor.get("pack")=="pack1","individual rack pickups")
	for id in ["heavy","plate","4x","silencer","grip","large","stock"]:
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
	check(ui.targets.bag.end.x<ui.targets[0].position.x and ui.targets.ground.position.x>ui.targets[0].end.x,"bag left, loot right")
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
		var path="res://thumbs/"+{"rounds":"ammo0","kits":"aid"}.get(id,id)+".png"
		check(ResourceLoader.exists(path),"thumbnail "+id)
	check(k.limit_space()==18,"base capacity")
	k.pickup("plate")
	check(not k.pickup("heavy") and "heavy" in k.nearby(),"reject overfill without loss")
	k.detach("plate",true)
	check(k.ground.has("plate") and not k.bag.has("plate"),"drop into world")
	k.pickup("plate")
	check(not k.ground.has("plate") and k.bag.has("plate"),"retrieve from ground")
	await drag_item("pack1",g.hud.targets.wear.get_center())
	check(k.limit_space()==72 and k.armor.pack=="pack1","drag pack onto guard")
	await drag_item("heavy",g.hud.targets.bag.get_center())
	check(k.bag.has("heavy") and k.owner("heavy")==-1,"drag into bag")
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
	for item in k.nearby(): await click_item(item)
	check(not k.detach("pack1") and k.armor.pack=="pack1","block overloaded pack removal")
	tap(KEY_TAB)
	await frames(4)
	g.body.position=Vector3(-1.8,0,0.45)
	await frames(3)
	tap(KEY_F)
	await frames(6)
	check(k.armor.pack=="pack2" and k.limit_space()==96 and k.owner("pack1")==-1,"ground pack upgrade")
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
	await drag_item("heavy",ui.targets.wear.get_center())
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
	check(flight.stock.size()==2 and k.bag.has("titan"),"one crate pickup")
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
