extends Node3D

# The server starts the flight and assigns an exit point on the same route to each jumper.
var route_start=Vector3.ZERO
var route_end=Vector3.ZERO

func route(rule):
	route_start=Vector3(rule.from,205,0)
	route_end=Vector3(rule.to,205,0)
var phase="ground"
var g
var roster=[]
var wait_left=0.0
var duration=12.0
var elapsed=0.0
var plane=Node3D.new()
var rotors=[]
var height=0.0
var opening=0.0
var requested=false
var auto_glide=false
var glide_target=Vector3.ZERO
var canopy
var timer=0.0

func setup(game,packet):
	g=game
	roster=packet.roster
	route(packet.rule)
	phase="waiting"
	wait_left=packet.wait
	duration=packet.flight
	add_child(plane)
	build_plane()
	plane.visible=false
	g.gear.visible=false
	g.zone.wall.visible=false
	g.body.position=g.world.at(-48+(g.spawn_id%3-1)*2,62+floor(g.spawn_id/3.0)*3)+Vector3.UP*0.08
	g.yaw=0
	g.body.rotation.y=0
	g.update_camera(1.0)

func part(at,size,tint,sides=0,angles=Vector3.ZERO):
	return g.world.part(plane,at,size,tint,sides,angles)

func build_plane():
	var green="425854"
	var silver="c3caba"
	var gold="f3a632"
	var ink="202e38"
	# Fuselage, sloping cockpit, belly and raised tail.
	part(Vector3.ZERO,Vector3(2.9,10,2.9),green,10,Vector3(0,0,PI/2))
	part(Vector3(5.6,-0.18,0),Vector3(2.34,2.3,2.52),green,10,Vector3(0,0,PI/2))
	part(Vector3(6.45,-0.22,0),Vector3(1.75,1.34,1.88),ink,10,Vector3(0,0,PI/2))
	part(Vector3(5.35,0.88,0),Vector3(1.85,0.84,2.2),ink,0,Vector3(0,0,-0.31))
	part(Vector3(0,-1.1,0),Vector3(9,0.5,1.97),silver)
	part(Vector3(-6.27,0.44,0),Vector3(1.78,4.62,1.86),green,8,Vector3(0,0,1.36))
	part(Vector3(-7.95,2.15,0),Vector3(2.06,3.61,0.31),green,0,Vector3(0,0,0.35))
	part(Vector3(-8.47,3.68,0),Vector3(2.14,0.51,0.34),gold,0,Vector3(0,0,0.35))
	part(Vector3(-7.52,1.36,0),Vector3(2.15,0.23,7.5),silver)
	for s in [-1,1]:
		part(Vector3(-2.96,-0.04,s*1.397),Vector3(1.34,1.69,0.09),ink)
		part(Vector3(-2.96,0.81,s*1.44),Vector3(1.42,0.12,0.08),gold)
		for i in 5: part(Vector3(i*0.92-1.41,0.17,s*1.43),Vector3(0.53,0.51,0.08),ink)
		part(Vector3(0.35,1.13,s*5.17),Vector3(3.48,0.36,10.18),green,0,Vector3(0,-0.085*s,s*0.009))
		part(Vector3(-0.03,1.12,s*9.65),Vector3(3.53,0.4,0.82),gold)
		part(Vector3(-1.64,1.06,s*6.26),Vector3(0.48,0.19,6.66),silver)
		for z in [3.25,6.64]:
			var at=Vector3(1.44,0.67,s*z)
			part(at,Vector3(1.14,3.5,1.14),silver,10,Vector3(0,0,PI/2))
			part(at+Vector3.RIGHT*1.47,Vector3(1.19,0.52,1.19),ink,10,Vector3(0,0,PI/2))
			var rotor=Node3D.new()
			plane.add_child(rotor)
			rotor.position=at+Vector3.RIGHT*1.91
			rotors.append(rotor)
			g.world.part(rotor,Vector3.ZERO,Vector3(0.56,0.42,0.42),gold,8,Vector3(0,0,PI/2))
			for j in 3:
				var angle=j*TAU/3
				var axis=Vector3(0,cos(angle),sin(angle))
				g.world.part(rotor,axis*0.84,Vector3(0.10,1.54,0.15),ink,0,Vector3(angle,0,0))
				g.world.part(rotor,axis*1.55,Vector3(0.12,0.21,0.17),gold,0,Vector3(angle,0,0))

static func make_canopy(parent,w):
	var root=Node3D.new()
	parent.add_child(root)
	for i in range(-4,5):
		var tip=Vector3(i*0.68,5.44-0.056*i*i,0)
		var color="ed843a" if abs(i) in [2,3] else ("163947" if abs(i)==4 else "ffe5ad")
		w.part(root,tip,Vector3(0.83,2.58,0.63),color,10,Vector3(PI/2,0,-i*0.15))
		if i%2!=0: continue
		for z in [-1,1]:
			var top=tip+Vector3(0,-0.12,z*0.91)
			var bottom=Vector3(signf(i)*0.41,1.83,0)
			var cord=w.part(root,(top+bottom)*0.5,Vector3(0.019,0.019,top.distance_to(bottom)),"293237")
			cord.look_at(root.to_global(top),Vector3.FORWARD)
	return root

func board(offset):
	phase="plane"
	elapsed=offset
	plane.position=route_start.lerp(route_end,elapsed/duration)
	plane.visible=true
	g.gear.visible=true
	g.zone.refresh_wall()
	g.body.visible=false
	g.body.velocity=Vector3.ZERO
	g.auto_run=false
	g.yaw=-PI/2
	g.pitch=-0.53
	for peer in g.net.peers.values(): peer.set_phase("plane")

func jump():
	if phase=="plane" and not requested:
		requested=true
		g.net.send({"op":"jump"})

func exit_plane(progress):
	phase="chute"
	auto_glide=progress>=1.0
	# Spread unattended squads across the last section of the route.
	var scale_factor=g.net.rule.radius/580.0
	glide_target=Vector3(route_end.x-(90+120*(g.net.side%2))*scale_factor,0,(floori(g.net.side/2.0)-2)*107.0*scale_factor)
	g.body.position=route_start.lerp(route_end,progress)+Vector3(-3,-2.4,(g.spawn_id%3-1)*0.77+(g.net.side-4.5)*3.0)
	g.body.velocity=Vector3(12,-3,0)
	g.body.visible=true
	g.rig.parachuting=true
	canopy=make_canopy(g.body,g.world)
	opening=0.0
	g.combat.sound("swing")

func update(dt):
	timer+=dt
	if phase=="waiting":
		wait_left=maxf(0,wait_left-dt)
		if not g.paused:
			g.move_player(dt)
			g.update_camera(dt)
			g.rig.pose(g,dt)
			g.rig.gun.visible=false
		return
	elapsed+=dt
	if plane.visible:
		plane.position=route_start.lerp(route_end,elapsed/duration)
		plane.position.y+=0.36*sin(elapsed*1.7)
		for rotor in rotors: rotor.rotate_x(dt*39)
		if elapsed>duration+7: plane.visible=false
	if phase=="plane":
		g.body.position=plane.position
		g.camera.position=plane.position+Vector3(-12,8,14)
		g.camera.look_at(plane.position+Vector3(4,-4,0))
		g.camera.fov=65
	elif phase=="chute":
		descend(dt)

func descend(dt):
	var body=g.body
	var axis=Vector2.ZERO
	if not g.paused and not g.zone.expanded:
		axis=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	body.rotation.y=g.yaw
	opening=minf(1,opening+dt*1.7)
	var lift=smoothstep(0,1,opening)
	if not axis.is_zero_approx(): auto_glide=false
	var target=body.basis*Vector3(axis.x,0,axis.y).normalized()*14
	if auto_glide:
		var offset=glide_target-body.position
		offset.y=0
		target=offset.limit_length(14.0)
	body.velocity.x=move_toward(body.velocity.x,target.x,dt*16)
	body.velocity.z=move_toward(body.velocity.z,target.z,dt*16)
	body.velocity.y=move_toward(body.velocity.y,-lerpf(14,7.5,lift),dt*21)
	body.move_and_slide()
	height=maxf(0,body.position.y-g.world.floor_at(body.position.x,body.position.z))
	canopy.scale=Vector3(maxf(0.07,lift),0.5+0.5*lift,maxf(0.07,lift))
	canopy.rotation.z=sin(timer*2)*0.032+axis.x*0.11
	g.rig.pose(g,dt)
	var pivot=body.position+Vector3.UP*2.5
	var back=Basis.from_euler(Vector3(clampf(g.pitch,-1.35,-0.08),g.yaw,0)).z
	var eye=pivot+back*10.5
	var hit=g.combat.ray(pivot,eye,1)
	g.camera.position=hit.position+hit.normal*0.18 if not hit.is_empty() else eye
	g.camera.look_at(pivot)
	if body.is_on_floor():
		phase="ground"
		canopy.queue_free()
		g.rig.parachuting=false
		body.velocity=Vector3.ZERO
		g.pitch=-0.09
		g.update_camera(0.1)
		g.net.send_pose()
		g.combat.emit_noise("land","TIẾP ĐẤT",32,-9)
		g.tell("ĐÃ TIẾP ĐẤT   •   F NHẶT ĐỒ")
