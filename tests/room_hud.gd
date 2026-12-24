extends SceneTree

# Offline UI checks. Run with --script tests/room_hud.gd in the editor binary.
var g

func _initialize():
	run.call_deferred()

func press(code):
	var event=InputEventKey.new()
	event.pressed=true
	event.keycode=code
	g._input(event)

func snap(label):
	await process_frame
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/"+label+".png")

func check_minimap():
	var net=g.net
	var zone=g.zone
	var rect=Rect2(0,0,188,188)
	var here=zone.map_pos(zone.player(),rect)
	var teammates=[{"side":0,"id":"b","name":"Mai","spawn":1},{"side":0,"id":"c","name":"An","spawn":2}]
	var enemy={"side":1,"id":"d","name":"Nam","spawn":3}
	for member in teammates+[enemy]:
		g.flight.roster.append(member)
		net.add_peer(member)
	assert(zone.teammate_markers(rect,here).is_empty())
	for member in teammates+[enemy]:
		net.receive({"op":"state","id":member.id,"phase":"ground","pos":[240,14,-180],
			"pose":[0,0,0,0,0,100],"weapon":"melee"})
	net.peers.c.position=Vector3(-300,14,180)
	var first=net.peers.b
	first.position=g.body.position+Vector3(3,4,-12)
	assert(g.hud.teammate_distance(first)=="13 m")
	first.position=g.world.at(g.body.position.x+3,g.body.position.z-12)
	await snap("squad-distance")
	first.position=Vector3(240,14,-180)
	var dots=zone.teammate_markers(rect,here)
	assert(dots.size()==2 and dots[0].color==zone.PIN_COLORS[1] and dots[1].color==zone.PIN_COLORS[2])
	assert(dots[0].pos.is_equal_approx(zone.map_pos(Vector2(240,-180),rect)))
	assert(dots[1].pos.is_equal_approx(zone.map_pos(Vector2(-300,180),rect)))
	await snap("minimap-team")
	for member in teammates: net.peers[member.id].position=g.body.position
	dots=zone.teammate_markers(rect,here)
	assert(dots[0].pos.distance_to(dots[1].pos)>=12)
	for dot in dots: assert(dot.pos.distance_to(here)>=14 and dot.point.is_equal_approx(here))
	net.receive({"op":"down","id":"b","ms":45000})
	dots=zone.teammate_markers(rect,here)
	assert(dots[0].down and not dots[1].down and dots[0].pos.distance_to(dots[1].pos)>=15)
	await snap("minimap-rescue")
	net.receive({"op":"revived","id":"b","hp":30})
	assert(not zone.teammate_markers(rect,here)[0].down)
	for member in teammates+[enemy]:
		net.receive({"op":"out","id":member.id,"name":member.name,"alive":30,"scores":[],
			"weapon":"leave","by":"","killer":""})
	assert(zone.teammate_markers(rect,here).is_empty())
	net.feed.clear()
	print("Minimap colors, positions, overlap, rescue, removal and enemy filtering OK")

func run():
	change_scene_to_file("res://range.tscn")
	await scene_changed
	g=current_scene
	var net=g.net
	var menu=net.menu
	var music=weakref(menu.music)
	var me={"id":"a","name":"KheGio"}
	var slots=[]
	slots.resize(30)
	slots[0]=me
	net.state={"members":[me],"id":"a","team":"ABCDEF","leader":true,"room":"654321",
		"busy":false,"queued":false,"host":true,"slots":slots,"locked":false,"profile":null}
	menu.refresh()
	menu.chat_input.text="Tin nhắn đang soạn"
	for i in 55:
		net.receive({"op":"chat","room":"654321","id":"b","name":"Mai","text":"[b]Tin %d[/b]" % i})
	menu.refresh()
	assert(menu.chat_rows.size()==50 and menu.chat_input.text!="")
	assert(menu.chat_log.get_parsed_text().contains("[b]Tin 54[/b]"))
	net.state.room=""
	menu.refresh()
	net.receive({"op":"chat","room":"654321","id":"b","name":"Mai","text":"Tin đến muộn"})
	assert(menu.chat_rows.is_empty() and not menu.chat_panel.visible and menu.chat_input.text=="")
	assert(not menu.chat_input.has_undo())
	print("Chat cleared on exit")
	net.receive({"op":"start","custom":true,"id":"a","team":"ABCDEF","alive":30,"plan":[],"seed":456,
		"rule":{"from":-510,"to":510,"wait":95,"rest":18,"move":45,"edges":[850,450,330,210,110,65,18,0],
			"centers":[[0,0],[120,-40],[70,-40],[90,-60],[125,-80],[105,-80],[110,-94],[110,-94]]},
		"wait":15,"flight":12,"roster":[{"side":0,"id":"a","name":"KheGio","spawn":0}]})
	var zone=g.zone
	assert(zone.radius==850 and zone.next_center==Vector2(120,-40))
	net.receive({"op":"pong","elapsed":95+22.5})
	assert(zone.moving and zone.center==Vector2(60,-20) and zone.radius==650)
	zone.update(22.5)
	assert(zone.phase==1 and zone.clock==18 and not zone.moving)
	assert(zone.center==Vector2(120,-40) and zone.next_center==Vector2(70,-40))
	zone.sync_online(95+63*6+45)
	zone.update(100)
	assert(zone.radius==0 and zone.outside and zone.clock==0 and not zone.wall.visible)
	zone.sync_online(0.0)
	print("Online circle preview, resume and closure OK")
	g.flight.phase="ground"
	g.gear.visible=true
	await check_minimap()
	assert(music.get_ref()==null)
	g.options.show_feed=true
	for i in 23:
		net.receive({"op":"out","alive":29-i,"id":str(i),"name":"NgườiChơi%02d" % i,
			"by":["An","Minh","·Hoàng","KheGio"][i%4],"killer":"a" if i%4==3 else "b",
			"weapon":["M4A1","frag","AKM","melee"][i%4],"scores":[]})
	assert(net.feed_rows().size()==5 and net.feed_rows()[0].target=="NgườiChơi22" and net.alive==7)
	await snap("recent24")
	press(KEY_L)
	assert(net.feed_open and net.feed_rows().size()==10)
	await snap("journal24")
	for i in 4: press(KEY_PAGEDOWN)
	assert(net.feed_page==2 and net.feed_rows().size()==3 and net.feed_rows().back().target=="NgườiChơi00")
	press(KEY_PAGEUP)
	assert(net.feed_page==1)
	press(KEY_ESCAPE)
	assert(not net.feed_open and not g.paused and net.feed_rows().size()==5)
	g.options.show_feed=false
	assert(net.feed_rows().is_empty())
	press(KEY_L)
	assert(net.feed_page==0 and net.feed_rows().size()==10)
	print("Recent five, full log, paging and feed setting OK")
	quit()
