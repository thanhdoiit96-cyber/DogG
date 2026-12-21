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
var gait=0.0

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
	equip(0)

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
		var tip=gear.models.assemble(root,slot,gear.mounts[slot] if slot<3 else {})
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

func pose(g,dt):
	clock+=dt
	var vel=g.body.basis.inverse()*g.body.velocity
	var speed=Vector2(vel.x,vel.z).length()
	if speed>0.04:
		direction=Vector3(-vel.x,0,-vel.z).normalized()
	stride=move_toward(stride,clampf(speed/0.68,0,1),dt*7.5)
	var low=g.crouch
	var flat=g.prone
	var upright=1.0-flat-low
	var ads=g.ads
	var bend=g.lean
	var pitch=maxf(g.pitch+g.kick,lerpf(-1.06,-0.22,flat))
	var sprint=g.sprint_blend
	var jumping=g.task=="vault" or not g.body.is_on_floor()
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
	var roll=wave*flat*0.14
	sk.set_bone_pose_rotation(0,Quaternion.from_euler(Vector3(0.12*low+1.49*flat,0.11*wave+roll,roll)))
	var forward=0.10*upright+0.29*low-0.25*flat+sprint*0.23
	sk.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(forward-pitch*(0.23-0.14*flat),-0.10*wave,bend*0.51)))
	sk.set_bone_pose_rotation(2,Quaternion.from_euler(Vector3(-0.055,-0.31*(1-flat),-roll)))
	sk.set_bone_pose_rotation(3,Quaternion.from_euler(Vector3(-0.13-0.86*flat-pitch*0.44-0.20*low,0.3*(1-flat),-bend*0.23)))
	sk.set_bone_pose_rotation(4,Quaternion(Vector3.RIGHT,-0.19*flat))
	var chest=sk.get_bone_global_pose(2)
	headgear.transform=sk.get_bone_global_pose(4)
	armor.transform=chest
	backpack.transform=chest*Transform3D(Basis.IDENTITY,Vector3(0,0.015,-0.279 if gear.armor.has("body") else -0.238))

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

	var shoulder=sk.get_bone_global_pose(8).origin
	var action=sin(g.action_fraction()*PI)
	var reload_pose=action if g.task in ["reload","heal","switch"] else 0.0
	var swing=action if g.task in ["melee","throw"] else 0.0
	var down=(sprint*0.65+reload_pose*0.83)*(1-0.81*flat)+g.hold_throw*0.5
	var pivot=Basis.from_euler(Vector3(-pitch+down-g.kick*1.8,-0.55*reload_pose+swing*0.6,-reload_pose*0.55+bend*0.13))
	var right=shoulder+pivot*Vector3(0.03,-0.13+0.135*ads,0.291-g.kick*0.4+0.2*swing)
	right+=Vector3(-0.025,0.052+0.03*absf(wave),0.012-wave*0.07)*flat
	if g.hold_throw>0:
		right=right.lerp(shoulder+Vector3(-0.2,0.23,-0.13),g.hold_throw)
	if selected>=3: right.y-=0.11*(1-g.hold_throw)
	# Solve clearance for the full kit before placing either wrist.
	var bottom=bottom_of(gun_parts,Transform3D(pivot,Vector3.ZERO))
	right.y=maxf(right.y,0.035-bottom)
	gun.transform=Transform3D(pivot,right)
	var grip=right+pivot*Vector3(-0.008,0.071,-0.041)
	solve(8,grip,Vector3(-0.51-flat*0.21,-1,-0.16))
	var support=right+pivot*Vector3(0.066,0.031,0.226 if selected<2 else 0.012)
	var left_shoulder=sk.get_bone_global_pose(5).origin
	if selected>=3: support=left_shoulder+Vector3(0.07,-0.255,0.34)
	support.y-=0.18*reload_pose
	var reach=left_shoulder+Vector3(0.043+0.053*wave,0,0.28+0.165*wave)
	reach.y=0.102+maxf(0,cos(gait))*0.092
	var plant=crawl*(1-ads)*(1-reload_pose)
	support=support.lerp(reach,plant)
	support.y=maxf(0.103,support.y)
	solve(5,support,Vector3(0.49+flat,-1,0))
	orient(7,Basis(Vector3.RIGHT,-0.44-plant*0.7))
	orient(10,Basis(Vector3.RIGHT,clampf(-pitch,-0.6,0.6)))
	var close=g.camera.position.distance_to(g.body.position+Vector3.UP*g.eye_height())<0.68
	var scoped=ads>0.94 and (gear.has("2x",selected) or gear.has("4x",selected) or gear.has("6x",selected))
	model.visible=not g.first_person and not close and not scoped
	gun.visible=model.visible and g.task not in ["heal","throw"]
	headgear.visible=model.visible
	armor.visible=model.visible
	backpack.visible=model.visible and ads<0.7
	viewgun.visible=not model.visible and g.task not in ["heal","throw"] and not scoped
	# Uniform scaling around the eye keeps the projected silhouette unchanged.
	var factor=lerpf(0.87,0.44,flat)
	viewgun.scale=Vector3.ONE*factor
	viewgun.position=Vector3(0.22-ads*0.22,-0.24+0.072*ads-down*0.19+0.04*swing,-0.48+g.kick-0.27*swing)*factor
	viewgun.rotation=Vector3(-down+g.kick+swing,PI+0.25*swing,0)
	if viewgun.visible:
		var lowest=bottom_of(view_parts,viewgun.global_transform)
		viewgun.global_position.y+=maxf(0,g.body.position.y+0.022-lowest)
