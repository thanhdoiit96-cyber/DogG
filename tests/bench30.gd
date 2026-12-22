extends SceneTree
# Launch with server/bench30.js. Only use an isolated guest profile.
var folder=OS.get_environment("BENCH_DIR")
var g
var net
var frames={}
var last=0
var last_phase=""
var reconnects=0
var recovering=false
var ground_time=0
var peak_memory=0

func _initialize():
	run.call_deferred()

func snap(label):
	await process_frame
	await RenderingServer.frame_post_draw
	var err=root.get_texture().get_image().save_png(folder+"/"+label+".png")
	assert(err==OK)
	last=0

func sample():
	var now=Time.get_ticks_usec()
	if net.reconnecting and not recovering: reconnects+=1
	recovering=net.reconnecting
	var phase=g.flight.phase
	if g.paused: g.pause_game(false)
	if phase=="chute":
		# Use the game's normal glide speed to observe the fight from nearby.
		g.flight.auto_glide=true
		g.flight.glide_target=Vector3(-48,14,40)
	if phase=="plane" and g.flight.elapsed>=5.35: g.flight.jump()
	if phase=="ground":
		if not ground_time:
			ground_time=now
			print("Touchdown ",g.body.position)
		g.yaw=0
		g.pitch=-0.1
		if net.peers.size()==0 and net.victory_left>0: phase="alone"
		elif net.peers.size()!=29 or net.alive!=30: phase="leaving"
		elif now-ground_time<3000000: phase="landing"
	if phase!=last_phase:
		print("Render ",phase," peers=",net.peers.size()," alive=",net.alive)
		last_phase=phase
		last=0
	if last and phase!="leaving":
		if not frames.has(phase): frames[phase]=[]
		var seen=0
		var received=0
		for p in net.peers.values():
			if p.received:
				received+=1
				if g.camera.is_position_in_frustum(p.position+Vector3.UP): seen+=1
		frames[phase].append([now-last,Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),seen,received,net.socket.get_available_packet_count() if net.socket else -1])
		peak_memory=maxi(peak_memory,OS.get_static_memory_usage())
	last=now

func run():
	create_timer(145).timeout.connect(func(): quit(2))
	change_scene_to_file("res://range.tscn")
	await scene_changed
	g=current_scene
	net=g.net
	var menu=net.menu
	menu.change_mode("guest")
	menu.player_name.text="KheGio"
	menu.action.pressed.emit()
	while net.state.is_empty(): await process_frame
	await snap("01-lobby")
	menu.custom(false)
	var room=OS.get_environment("BENCH_ROOM")
	while menu.code.text!=room:
		await process_frame
		for row in menu.rooms:
			if row.code==room:
				menu.choose_room(row)
				break
	await snap("02-password")
	menu.secret.text=OS.get_environment("BENCH_PASS")
	menu.submit_room()
	while net.state.room!=room: await process_frame
	await snap("03-seats")
	# Click the third seat on team ten using real mouse input.
	var at=menu.room_panel.global_position+Vector2(464,588)
	for down in [true,false]:
		var ev=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		ev.position=at
		root.push_input(ev,true)
		await process_frame
	while net.state.slots[29]==null: await process_frame
	assert(net.state.slots[29].id==net.state.id)
	await snap("04-selected")
	while net.state.slots.count(null)>0: await process_frame
	await snap("05-full")
	while not g.online: await process_frame
	assert(net.custom and net.alive==30 and net.peers.size()==29)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	process_frame.connect(sample)
	while last_phase!="ground": await process_frame
	await create_timer(6).timeout
	await snap("06-match")
	while last_phase!="alone": await process_frame
	await create_timer(10).timeout
	process_frame.disconnect(sample)
	var file=FileAccess.open(folder+"/frames.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"samples":frames,"resolution":[root.size.x,root.size.y],
		"adapter":RenderingServer.get_video_adapter_name(),"peakStatic":peak_memory,
		"reconnects":reconnects,"won":net.won,"xp":net.xp,"drawn":Engine.get_frames_drawn()}))
	file.close()
	net.disconnect_player()
	quit()
