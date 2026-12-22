extends Node3D

var model = preload("res://Guard.glb").instantiate()
var sk: Skeleton3D
var stride=0.0
var crawl=0.0
var direction=Vector3.BACK
var airborne=0.0
var gun = Node3D.new()
var viewgun = Node3D.new()
var muzzle: Node3D
var barrel
var clock = 0.0
var world
var selected = -1
var headgear=Node3D.new()
var armor=Node3D.new()
var backpack=Node3D.new()
var gear
var gun_parts=[]
var view_parts=[]
var sight_height=0.0
var pin_hand: Node3D
var gait=0.0
var remote=false
var preview=false
var parachuting=false
var wounded=false
var wound_time=0.0
var drag_phase=0.0
var transition_from=[]
var transition_hips=Vector3.ZERO

func setup(env,camera,loadout):
	gear=loadout
	world=env
	rotation.y=PI
	add_child(model)
	add_child(headgear)
	add_child(armor)
	add_child(backpack)
	add_child(gun)
	camera.add_child(viewgun)
	sk=model.get_node("Guard/Skeleton3D")

func refresh():
	for root in [headgear,armor,backpack]:
		for m in root.get_children():
			root.remove_child(m)
			m.queue_free()
	if gear.armor.has("head"):
		var hat=gear.models.place(headgear,gear.armor.head,Vector3(0,0.166,0.013))
		hat.scale=Vector3.ONE*1.05
	if gear.armor.has("body"):
		gear.models.place(armor,gear.armor.body,Vector3(0,0.006,0))
	if gear.armor.has("pack"):
		gear.models.place(backpack,gear.armor.pack)
	var active=selected
	selected=-1
	equip(active)

func equip(slot):
	if selected==slot: return
	selected=slot
	if is_instance_valid(pin_hand): pin_hand.queue_free()
	pin_hand=null
	if slot==3:
		pin_hand=Node3D.new()
		pin_hand.visible=false
		viewgun.get_parent().add_child(pin_hand)
		world.part(pin_hand,Vector3.ZERO,Vector3(0.092,0.081,0.11),"cf9067",7)
		world.part(pin_hand,Vector3(-0.12,-0.105,0.08),Vector3(0.109,0.36,0.112),"dfdfdf",7,Vector3(-0.65,0,-0.85))
	for root in [gun,viewgun]:
		for c in root.get_children():
			root.remove_child(c)
			c.queue_free()
		if root==viewgun:
			world.part(root,Vector3(0,-0.048,0.01),Vector3(0.088,0.09,0.098),"cf9067",7)
			world.part(root,Vector3(-0.035,-0.126,-0.104),Vector3(0.104,0.31,0.098),"dfdfdf",7,Vector3(0.94,0,-0.22))
			if slot<2:
				world.part(root,Vector3(0.027,-0.004,0.31),Vector3(0.088,0.088,0.12),"cf9067",7)
				world.part(root,Vector3(0.137,-0.147,0.256),Vector3(0.107,0.34,0.11),"dfdfdf",7,Vector3(0.39,0,0.7))
		var item=gear.guns[slot] if slot<3 else ""
		var tip=gear.models.assemble(root,gear.family(slot),gear.mounts[slot] if slot<3 else {},item)
		if root==viewgun and slot<3:
			sight_height=root.get_node(item).get_aabb().end.y
		var bounds=[]
		for part in root.get_children():
			bounds.append([part.transform,part.get_aabb()])
		if root==gun: gun_parts=bounds
		else: view_parts=bounds
		muzzle=Node3D.new()
		root.add_child(muzzle)
		muzzle.position=tip
		if root==gun: barrel=muzzle

# Rotate a limb in skeleton space, preserving its length and parent pose.
func point_bone(idx, direction):
	var parent_basis=sk.get_bone_global_pose(sk.get_bone_parent(idx)).basis.orthonormalized()
	var axis=sk.get_bone_rest(idx+1).origin.normalized()
	sk.set_bone_pose_rotation(idx,Quaternion(axis,(parent_basis.inverse()*direction).normalized()))

func solve(idx, target, pole):
	var start=sk.get_bone_global_pose(idx).origin
	var axis=(target-start).normalized()
	var a=sk.get_bone_rest(idx+1).origin.length()
	var b=sk.get_bone_rest(idx+2).origin.length()
	var d=clampf(target.distance_to(start),absf(a-b)+0.001,a+b-0.001)
	var along=(a*a-b*b+d*d)/(2*d)
	var joint=axis*along+pole.slide(axis).normalized()*sqrt(maxf(0,a*a-along*along))
	point_bone(idx,joint)
	point_bone(idx+1,axis*d-joint)

func orient(idx,basis):
	var parent=sk.get_bone_global_pose(sk.get_bone_parent(idx)).basis
	sk.set_bone_pose_rotation(idx,(parent.inverse()*basis).orthonormalized().get_rotation_quaternion())

func bottom_of(parts,pose_transform):
	var lowest=INF
	for part in parts:
		var bounds=pose_transform*part[0]*part[1]
		lowest=minf(lowest,bounds.position.y)
	return lowest

func hide_payload():
	gun.visible=false
	for m in viewgun.get_children():
		if m is MeshInstance3D and m.name.begins_with("ammo"): m.visible=false

func fit_armor():
	var chest=sk.get_bone_global_pose(2)
	headgear.transform=sk.get_bone_global_pose(4)
	armor.transform=chest
	backpack.transform=chest*Transform3D(Basis.IDENTITY,Vector3(0,0.015,-0.279 if gear.armor.has("body") else -0.238))

func pose(g,dt):
	var knocked=g.down if remote else g.net.down
	if knocked!=wounded:
		wounded=knocked
		wound_time=0.0
		drag_phase=0.0
		transition_hips=sk.get_bone_pose_position(0)
		transition_from.clear()
		for i in sk.get_bone_count(): transition_from.append(sk.get_bone_pose_rotation(i))
		airborne=0.0
		stride=0.0
	if wounded or not transition_from.is_empty(): wound_time+=dt
	clock+=dt
	var vel=g.body.basis.inverse()*g.body.velocity
	var speed=Vector2(vel.x,vel.z).length()
	if speed>0.04:
		direction=Vector3(-vel.x,0,-vel.z).normalized()
	stride=move_toward(stride,clampf(speed/0.68,0,1),dt*7.5)
	if wounded:
		wounded_pose(g,dt,speed)
	else:
		normal_pose(g,dt,speed)
	if not transition_from.is_empty():
		var duration=0.22 if wounded else 0.27
		var weight=smoothstep(0.0,duration,wound_time)
		sk.set_bone_pose_position(0,transition_hips.lerp(sk.get_bone_pose_position(0),weight))
		for i in transition_from.size():
			sk.set_bone_pose_rotation(i,transition_from[i].slerp(sk.get_bone_pose_rotation(i),weight))
		# Interpolating the hips and knees can arc the boots through the floor.
		for leg in [11,14]:
			var ankle=sk.get_bone_global_pose(leg+2)
			var clearance=0.103+0.124*clampf(-ankle.basis.z.y,0,1)
			if ankle.origin.y<clearance:
				var knee=sk.get_bone_global_pose(leg+1).origin
				ankle.origin.y=clearance
				solve(leg,ankle.origin,knee-sk.get_bone_global_pose(leg).origin)
				orient(leg+2,ankle.basis)
		if weight>=1: transition_from.clear()
		if not wounded and weight<0.8:
			gun.visible=false
			viewgun.visible=false
	fit_armor()

# The guard faces +Z in skeleton space. Drop onto one knee, catch the
# fall with the hands, then shift weight between forearms as the legs drag.
func wounded_pose(g,dt,speed):
	gun.visible=false
	viewgun.visible=false
	if pin_hand: pin_hand.visible=false
	model.visible=remote or (not g.first_person and g.camera.position.distance_to(g.body.position+Vector3.UP*g.eye_height())>=0.68)
	headgear.visible=model.visible
	armor.visible=model.visible
	backpack.visible=model.visible

	# A player already lying down must never pop back up to their knees.
	var kneel=smoothstep(0.25,0.61,transition_hips.y)*(1.0-smoothstep(0.16,0.43,wound_time))
	var impact=smoothstep(0.26,0.43,wound_time)*(1.0-smoothstep(0.43,0.72,wound_time))
	drag_phase+=dt*minf(speed,1.15)*TAU/0.91
	crawl=stride*smoothstep(0.34,0.64,wound_time)
	var pull=sin(drag_phase)*crawl
	var sway=cos(drag_phase)*crawl
	var breath=sin(wound_time*4.3)+0.32*sin(wound_time*8.6)
	var hips=Vector3(0.035*sway-0.024,0.306+0.022*pull-0.058*impact,-0.205+0.032*pull)
	hips=hips.lerp(Vector3(-0.065,0.49,-0.11),kneel)
	sk.set_bone_pose_position(0,hips)
	sk.set_bone_pose_rotation(0,Quaternion.from_euler(Vector3(1.21-0.89*kneel,0.14*pull-0.09,0.08*sway)))
	sk.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(0.24+0.14*impact-0.05*breath,-0.14*pull,0.06)))
	sk.set_bone_pose_rotation(2,Quaternion.from_euler(Vector3(0.12-0.14*crawl,0.09*sway,-0.14*pull)))
	sk.set_bone_pose_rotation(3,Quaternion.from_euler(Vector3(-0.46-0.2*crawl+0.11*breath,0.15+0.08*pull,0.1)))
	sk.set_bone_pose_rotation(4,Quaternion(Vector3.RIGHT,-0.13+0.15*impact))

	for side in [1,-1]:
		var leg=11 if side==1 else 14
		var arm=5 if side==1 else 8
		# One knee tucks out to push while the injured leg trails behind.
		var hip=sk.get_bone_global_pose(leg).origin
		var angle=1.67-0.64*pull if side==1 else 0.26+0.15*pull
		angle=lerpf(angle,2.73 if side==1 else 2.38,kneel)
		var thigh=sk.get_bone_rest(leg+1).origin.length()
		var drop=clampf(hip.y-0.095-0.055*maxf(0,sway*side),0,thigh-0.001)
		var span=sqrt(thigh*thigh-drop*drop)
		point_bone(leg,Vector3(side*sin(angle)*span,-drop,-cos(angle)*span))
		var knee=sk.get_bone_global_pose(leg+1).origin
		var boot=Vector3(side*0.225,0.225,-0.99+0.07*side*pull)
		boot=boot.lerp(Vector3(side*0.18,0.225,-0.38),kneel)
		solve_shin(leg,knee,boot)
		orient(leg+2,Basis.from_euler(Vector3(1.36,side*0.18,side*0.34)))

		var lift=maxf(0,side*sway)
		var wrist=Vector3(side*0.235,0.078+lift*0.105,0.57)
		wrist+=direction*(0.176*side*pull)
		wrist.x+=side*lift*0.06
		wrist=wrist.lerp(Vector3(side*0.29,0.38+0.062*side,0.49),kneel)
		# Flare the elbows on impact so the forearms stay above the ground.
		var brace=1.0-smoothstep(0.26,0.42,sk.get_bone_global_pose(arm).origin.y)
		solve(arm,wrist,Vector3(side*(0.62+brace),-0.74+brace*0.92,-0.67))
		var palm=Basis(Vector3.BACK,side*1.42)*Basis(Vector3.RIGHT,-1.18)
		orient(arm+2,palm.slerp(Basis(Vector3.RIGHT,-0.71),kneel))

func solve_shin(leg,knee,boot):
	var length=sk.get_bone_rest(leg+2).origin.length()
	var rise=boot.y-knee.y
	var along=Vector3(boot.x-knee.x,0,boot.z-knee.z).normalized()
	point_bone(leg+1,along*sqrt(length*length-rise*rise)+Vector3.UP*rise)

func normal_pose(g,dt,speed):
	var low=g.crouch
	var flat=g.prone
	var upright=1.0-flat-low
	var ads=g.ads
	var bend=g.lean
	var pitch=maxf(g.pitch+g.kick,lerpf(-1.06,-0.22,flat))
	var sprint=g.sprint_blend
	var jumping=not preview and (absf(g.body.velocity.y)>2 if remote else g.task=="vault" or not g.body.is_on_floor())
	airborne=move_toward(airborne,1 if jumping else 0,dt*10)
	var rate=lerpf(5.5+speed*1.25,4.8+speed*1.4,flat)
	gait+=dt*rate*stride
	crawl=flat*stride
	var wave=sin(gait)*stride
	var pulse=cos(gait*2.0)*stride
	var breath=sin(clock*2.7)*0.006*(0.1 if g.steady else 1.0)
	var hips=Vector3(0.025*wave,0.986*upright+0.614*low+0.157*flat,-0.014*upright-0.13*low-0.34*flat)
	hips.y+=breath+lerpf(0.018,0.009,flat)*pulse-0.049*stride*upright
	hips.z+=0.031*pulse*flat
	sk.set_bone_pose_position(0,hips)
	var slash=g.action_fraction() if g.task=="melee" else 0.0
	var sweep_angle=(smoothstep(0.0,0.26,slash)-2.0*smoothstep(0.26,0.72,slash)+smoothstep(0.72,1.0,slash))
	var extension=sin(slash*PI)
	var roll=wave*flat*0.14
	sk.set_bone_pose_rotation(0,Quaternion.from_euler(Vector3(0.12*low+1.49*flat,0.11*wave+roll,roll)))
	var forward=0.10*upright+0.29*low-0.25*flat+sprint*0.23
	sk.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(forward-pitch*(0.23-0.14*flat),-0.10*wave-0.52*sweep_angle,bend*0.51)))
	sk.set_bone_pose_rotation(2,Quaternion.from_euler(Vector3(-0.055,-0.31*(1-flat),-roll)))
	sk.set_bone_pose_rotation(3,Quaternion.from_euler(Vector3(-0.13-0.86*flat-pitch*0.44-0.20*low,0.3*(1-flat),-bend*0.23)))
	sk.set_bone_pose_rotation(4,Quaternion(Vector3.RIGHT,-0.19*flat))
	var throwing=g.task=="throw"
	var toss_phase=g.action_fraction() if throwing else 0.0
	var sweep=smoothstep(0.02,0.46,toss_phase)
	var follow=smoothstep(0.43,1.0,toss_phase)
	var pull=sin(PI*clampf(g.cooking/0.3,0,1)) if g.pin_out and g.primed else 0.0
	if throwing or g.hold_throw>0:
		var twist=lerpf(-0.42,0.64,sweep)*(1-follow) if throwing else -0.42*g.hold_throw
		sk.set_bone_pose_rotation(2,Quaternion.from_euler(Vector3(-0.055+0.22*sweep*(1-follow),(-0.31+twist)*(1-flat),-roll)))

	# Alternate planted and advancing legs. When prone the flexed knee goes out,
	# keeping the shin above the ground while the opposite arm reaches forward.
	for i in [11,14]:
		var side=1 if i==11 else -1
		var swing_phase=maxf(0,cos(gait)*side)*stride
		var step=side*wave
		var foot=Vector3(side*(0.147+low*0.055),0.103+swing_phase*(0.157+sprint*0.13),-0.04+side*(0.065+low*0.12))
		var travel=direction*step*(0.323+sprint*0.089-low*0.104)
		travel.x*=0.39
		foot+=travel
		var tuck=clampf(0.13*flat+(0.5+side*wave*0.5)*crawl*0.82,0,1)
		var boot=Vector3(side*(0.203+tuck*0.18),0.193+0.023*tuck,-1.212+0.27*tuck)
		boot.x+=direction.x*crawl*side*wave*0.087
		foot=foot.lerp(boot,flat)
		foot=foot.lerp(hips+Vector3(side*0.18,-0.585,side*0.34),airborne)
		solve(i,foot,Vector3(side*(0.17+low*0.25+flat),-0.38*flat,1.0-flat))
		orient(i+2,Basis.from_euler(Vector3(0.43*swing_phase+flat*1.38+airborne*0.29,side*0.12,side*flat*0.67)))

	if parachuting:
		for j in [5,8]:
			var side=1 if j==5 else -1
			solve(j,Vector3(0.41*side,1.83,0.08),Vector3(0.9*side,0.18,-0.25))
		gun.visible=false
		viewgun.visible=false
		model.visible=true
		return
	var shoulder=sk.get_bone_global_pose(8).origin
	var action=sin(g.action_fraction()*PI)
	var reload_pose=action if g.task in ["reload","heal","drink","switch"] else 0.0
	var down=(sprint*0.65+reload_pose*0.83)*(1-0.81*flat)+g.hold_throw*0.5
	var pivot=Basis.from_euler(Vector3(-pitch+down-g.kick*1.8,-0.55*reload_pose,-reload_pose*0.55+bend*0.13))
	var right=shoulder+pivot*Vector3(0.03,-0.13+0.135*ads,0.291-g.kick*0.4)
	right+=Vector3(-0.025,0.052+0.03*absf(wave),0.012-wave*0.07)*flat
	if selected>=3: right.y-=0.11
	if g.task=="melee":
		var arc=-1.16*sweep_angle
		var reach=Basis(Vector3.UP,arc)*Vector3(0,0,0.56)
		right=right.lerp(shoulder+reach+Vector3(0,0.14*sweep_angle-0.08,0),extension)
		pivot=Basis(Vector3.UP,arc)*Basis(Vector3.RIGHT,extension*1.29-pitch)*Basis(Vector3.BACK,extension*0.63)
	var ready=shoulder+Vector3(-0.18,0.22,-0.18+0.18*flat)
	var pin=shoulder+Vector3(0.13,0.016,0.31)
	if throwing:
		var arc=Vector3(-0.19+0.27*sweep,0.22+0.24*sin(PI*sweep)-0.31*sweep,-0.18+0.69*sweep)
		right=(shoulder+arc).lerp(right,follow)
	elif g.hold_throw>0:
		right=right.lerp(ready.lerp(pin,pull),g.hold_throw)
	# Solve clearance for the full kit before placing either wrist.
	var bottom=bottom_of(gun_parts,Transform3D(pivot,Vector3.ZERO))
	right.y=maxf(right.y,0.035-bottom)
	gun.transform=Transform3D(pivot,right)
	var grip=right+pivot*Vector3(-0.008,0.071,-0.041)
	solve(8,grip,Vector3(-0.51-flat*0.21,-1,-0.16))
	var support=right+pivot*Vector3(0.066,0.031,0.226 if selected<2 else 0.012)
	var left_shoulder=sk.get_bone_global_pose(5).origin
	if selected>=3:
		support=left_shoulder+Vector3(0.07,-0.255,0.34)
		var point=left_shoulder+Vector3(-0.05,0.01,0.52)
		support=support.lerp(point,(1-sweep) if throwing else g.hold_throw)
		support=support.lerp(pin+Vector3(0.045,0.05,0.02),pull)
	support.y-=0.18*reload_pose
	var reach=left_shoulder+Vector3(0.043+0.053*wave,0,0.28+0.165*wave)
	reach.y=0.102+maxf(0,cos(gait))*0.092
	var plant=crawl*(1-ads)*(1-reload_pose)
	support=support.lerp(reach,plant)
	support.y=maxf(0.103,support.y)
	solve(5,support,Vector3(0.49+flat,-1,0))
	orient(7,Basis(Vector3.RIGHT,-0.44-plant*0.7))
	orient(10,Basis(Vector3.RIGHT,clampf(-pitch,-0.6,0.6)))
	if remote:
		gun.visible=true
		return
	var close=g.camera.position.distance_to(g.body.position+Vector3.UP*g.eye_height())<0.68
	var sight=g.sight_blend
	model.visible=not g.first_person and not close and sight<0.65
	gun.visible=model.visible and g.task not in ["heal","drink"] and not (throwing and g.released)
	headgear.visible=model.visible
	armor.visible=model.visible
	backpack.visible=model.visible and ads<0.7
	viewgun.visible=not model.visible and g.task not in ["heal","drink"]
	if selected in [3,4] and not throwing:
		for m in viewgun.get_children():
			if m is MeshInstance3D and m.name.begins_with("ammo"): m.visible=true
	# Uniform scaling around the eye keeps the projected silhouette unchanged.
	var factor=lerpf(0.87,0.44,flat)
	viewgun.scale=Vector3.ONE*factor
	viewgun.position=Vector3(0.22-ads*0.22,-0.24+0.072*ads-down*0.19,-0.48+g.kick)*factor
	viewgun.rotation=Vector3(-down+g.kick,PI,0)
	if g.task=="melee":
		viewgun.position+=Vector3(0.45*sweep_angle-0.18*extension,0.14*sweep_angle,-0.05*extension)*factor
		viewgun.rotation=Vector3(1.1*extension,PI-1.25*sweep_angle,0.56*extension)
	if selected<3:
		# Render the reticle on the optical axis while keeping the receiver below it.
		var optic=gear.mounts[selected].get("optic","")
		if optic!="":
			var glass=viewgun.get_node_or_null(gear.models.current(optic))
			if glass: glass.visible=sight<0.5
		var depth=0.34+0.26*sight
		var clearance=depth*tan(deg_to_rad(g.camera.fov*0.5))*(0.56 if optic in ["2x","4x","6x"] else 0.36)
		var aligned=Vector3(0,-sight_height-clearance,-depth+g.kick*0.22)
		viewgun.position=viewgun.position.lerp(aligned*factor,sight)
		viewgun.rotation.x*=1.0-0.86*sight
	elif selected in [3,4]:
		var lifted=Vector3(0.25,-0.035,-0.43).lerp(Vector3(0.055,-0.12,-0.45),pull)
		if throwing:
			var hand=lifted.lerp(Vector3(0.11,-0.14,-0.68),sweep)
			hand.y+=0.12*sin(sweep*PI)
			viewgun.position=(hand.lerp(Vector3(0.24,-0.47,-0.42),follow))*factor
			viewgun.rotation.x=0.55-1.1*sweep
		else: viewgun.position=viewgun.position.lerp(lifted*factor,g.hold_throw)
	if pin_hand:
		pin_hand.visible=viewgun.visible and pull>0.02
		pin_hand.scale=Vector3.ONE*factor
		pin_hand.position=Vector3(-0.34,-0.38,-0.36).lerp(Vector3(-0.008,-0.07,-0.428),pull)*factor
	if viewgun.visible:
		var lowest=bottom_of(view_parts,viewgun.global_transform)
		viewgun.global_position.y+=maxf(0,g.body.position.y+0.022-lowest)
