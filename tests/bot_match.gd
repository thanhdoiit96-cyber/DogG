extends SceneTree

# Requires an empty local Worker. This test must never enter the public queue.
func _initialize():
	OS.set_environment("RED_MESA_LOCAL","1")
	run.call_deferred()

func run():
	create_timer(150).timeout.connect(func():
		push_error("Local bot match timed out")
		quit(1))
	change_scene_to_file("res://range.tscn")
	await scene_changed
	var g=current_scene
	var net=g.net
	if net.endpoint()!="ws://127.0.0.1:8787/v4":
		quit(1)
		return
	net.connect_player("LocalBotTest")
	while net.state.is_empty(): await create_timer(0.1).timeout
	net.send({"op":"queue"})
	print("Waiting for local bot fill")
	while not g.online or g.flight.phase=="waiting": await create_timer(0.1).timeout
	assert(net.peers.size()==29 and net.alive==30 and g.flight.roster.size()==30)
	assert(g.zone.radius==850 and g.zone.next_center!=Vector2.ZERO)
	print("30 players, next center ",g.zone.next_center)
	while g.flight.elapsed<14: await create_timer(0.1).timeout
	assert(net.peers.values().all(func(p): return p.phase=="chute" and p.received))
	print("29 parachutes")
	while g.flight.elapsed<41: await create_timer(0.1).timeout
	var armed=0
	for peer in net.peers.values():
		assert(peer.phase=="ground")
		if peer.weapon.begins_with("gun"): armed+=1
	assert(armed>=20)
	print("Bot match OK, armed peers ",armed)
	net.disconnect_player()
	quit()
