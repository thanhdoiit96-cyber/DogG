extends Node3D

var model = preload("res://Sheriff.glb").instantiate()
var sk: Skeleton3D
var anim: AnimationPlayer
var gun = Node3D.new()
var viewgun = Node3D.new()
var muzzle: Node3D
var barrel
var clock = 0.0
var world
var selected = -1
var sling=Node3D.new()
var gait=0.0

func setup(env,camera):
	world=env
	rotation.y=PI
	add_child(model)
	add_child(sling)
	world.part(sling,Vector3(0,0,-0.025),Vector3(0.10,0.52,0.08),"422d25")
	world.part(sling,Vector3(0,0.4,0),Vector3(0.053,0.55,0.053),"24303b",7)
	world.part(sling,Vector3(0,0.27,0),Vector3(0.09,0.3,0.08),"91452b")
	world.part(sling,Vector3(0,-0.31,0),Vector3(0.145,0.25,0.09),"8f4c2a")
	for k in 4:
		world.part(sling,Vector3(0,-0.08+0.043*k,-0.077),Vector3(0.105,0.029,0.024),"ecb349")
	add_child(gun)
	camera.add_child(viewgun)
	sk=model.get_node("Armature/Skeleton3D")
	anim=model.get_node("AnimationPlayer")
	anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in anim.get_animation_list():
		anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	equip(0)

func equip(slot):
	if selected==slot: return
	selected=slot
	for root in [gun,viewgun]:
		for c in root.get_children():
			root.remove_child(c)
			c.queue_free()
		var metal="27333b"
		var wood="a65329"
		var brass="efac48"
		var dark="17212a"
		if root==viewgun:
			world.part(root,Vector3(0,-0.048,0.01),Vector3(0.115,0.097,0.111),"6b4632",7)
			world.part(root,Vector3(-0.035,-0.126,-0.104),Vector3(0.118,0.31,0.11),"d4c9b0",7,Vector3(0.94,0,-0.22))
			if slot<2:
				world.part(root,Vector3(0.045,-0.04,0.31),Vector3(0.135,0.103,0.14),"6b4632",7)
				world.part(root,Vector3(0.155,-0.175,0.256),Vector3(0.124,0.34,0.135),"d4c9b0",7,Vector3(0.39,0,0.7))
		var length=[0.68,0.77,0.33,0.1,0.1,0.07][slot]
		if slot<3:
			world.part(root,Vector3(0,-0.055,0),Vector3(0.075,0.19,0.1),wood,0,Vector3(-0.25,0,0))
			world.part(root,Vector3(0,0.048,0.09),Vector3(0.094,0.105,0.32),metal)
			world.part(root,Vector3(0,0.066,length*0.59),Vector3(0.051,length*0.82,0.051),dark,8,Vector3(PI/2,0,0))
			world.part(root,Vector3(0,0.105,length-0.04),Vector3(0.024,0.054,0.026),brass)
			if slot!=2:
				world.part(root,Vector3(0,0.003,-0.2),Vector3(0.089,0.13,0.27),wood,0,Vector3(-0.13,0,0))
				world.part(root,Vector3(0,0,-0.34),Vector3(0.095,0.146,0.03),dark)
				world.part(root,Vector3(0,0.015,0.345),Vector3(0.099,0.096,0.26),wood)
				for j in 4:
					world.part(root,Vector3(0,0.016,0.25+j*0.06),Vector3(0.105,0.099,0.019),metal)
				if slot==0:
					world.part(root,Vector3(0,-0.086,0.14),Vector3(0.078,0.25,0.1),dark,0,Vector3(-0.18,0,0))
					world.part(root,Vector3(0,0.142,0.05),Vector3(0.084,0.19,0.084),metal,8,Vector3(PI/2,0,0))
					world.part(root,Vector3(0,0.142,-0.048),Vector3(0.067,0.01,0.067),"50b5bc",8,Vector3(PI/2,0,0))
				else:
					world.part(root,Vector3(0,0.018,0.52),Vector3(0.044,0.36,0.044),metal,8,Vector3(PI/2,0,0))
			else:
				world.part(root,Vector3(0,0.052,0.076),Vector3(0.135,0.114,0.135),brass,8,Vector3(PI/2,0,0))
		elif slot<5:
			world.part(root,Vector3.ZERO,Vector3(0.12,0.145,0.12),"617040" if slot==3 else "47849a",7)
			world.part(root,Vector3(0,0.09,0),Vector3(0.055,0.055,0.068),metal)
			world.part(root,Vector3(0,0.027,0),Vector3(0.126,0.017,0.126),brass,7)
		else:
			world.part(root,Vector3.ZERO,Vector3(0.05,0.22,0.054),wood)
			world.part(root,Vector3(0,0.23,0),Vector3(0.04,0.27,0.09),"c3d2d5",-5)
		muzzle=Node3D.new()
		root.add_child(muzzle)
		muzzle.position=Vector3(0,0.066,length)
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

func pose(g,dt):
	clock+=dt
	var vel=g.body.basis.inverse()*g.body.velocity
	var speed=Vector2(vel.x,vel.z).length()
	var clip="Idle" if speed<0.25 else ("Run" if speed>4.6 else "Walk")
	if anim.current_animation!=clip:
		anim.play(clip,0.13)
	anim.speed_scale=1.0 if clip=="Idle" else clampf(speed/3.35,0.55,1.6)
	anim.advance(dt)
	var crouch=g.crouch
	var prone=g.prone
	var bend=g.lean
	var ads=g.ads
	var pitch=g.pitch+g.kick
	var jump=0.0 if g.body.is_on_floor() else 1.0
	gait+=dt*minf(speed*3.5,12.0)
	var phase=gait
	var cycle=sin(phase)*minf(speed,1.0)
	var hips=sk.get_bone_pose_position(0)
	hips.y=lerpf(hips.y,0.645+0.03*absf(cycle),crouch)
	hips.y=lerpf(hips.y,0.215,prone)
	hips.z=-0.12*crouch-0.42*prone
	sk.set_bone_pose_position(0,hips)
	sk.set_bone_pose_rotation(0,Quaternion(Vector3.RIGHT,prone*1.49))
	sk.set_bone_pose_rotation(1,Quaternion.from_euler(Vector3(0.11+crouch*0.23+g.sprint_blend*0.21-0.25*pitch,0,bend*0.48)))
	sk.set_bone_pose_rotation(2,Quaternion.from_euler(Vector3(-0.08,-0.32*(1-prone),0)))
	sk.set_bone_pose_rotation(3,Quaternion.from_euler(Vector3(-0.12-prone*1.1-pitch*0.45,0.3*(1-prone),-bend*0.25)))
	sk.set_bone_pose_rotation(4,Quaternion.IDENTITY)
	var chest=sk.get_bone_global_pose(2)
	sling.transform=chest*Transform3D(Basis(Vector3.BACK,0.63),Vector3(0,0.008,-0.18))
	sling.visible=not g.first_person and ads<0.56
	for i in [11,14]:
		var side=1 if i==11 else -1
		if crouch>0.01 or prone>0.01 or jump>0 or (speed>0.2 and (vel.z>0 or absf(vel.x)>0.2)):
			var foot=sk.get_bone_global_pose(i+2).origin
			var step=side*cycle
			var dir=Vector3(-vel.x,0,-vel.z).normalized()
			if vel.z>0 or absf(vel.x)>0.2:
				foot=Vector3(side*0.126,0.106+maxf(0,cos(phase)*side)*0.18,0)+dir*step*0.32
			foot=foot.lerp(Vector3(side*0.16,0.108+maxf(0,cos(phase)*side)*minf(speed,1)*0.11,-0.08)+dir*step*0.32,crouch)
			foot=foot.lerp(Vector3(side*0.21,0.1,-1.23+step*0.09),prone)
			foot=foot.lerp(hips+Vector3(side*0.17,-0.62,side*0.33),jump)
			solve(i,foot,Vector3(side*0.32,-prone,1.0))
			sk.set_bone_pose_rotation(i+2,sk.get_bone_global_pose(i+1).basis.get_rotation_quaternion().inverse()*Quaternion(Vector3.RIGHT,prone*1.25))
	var shoulder=sk.get_bone_global_pose(8).origin
	var action=sin(g.action_fraction()*PI)
	var reload_pose=action if g.task in ["reload","heal","switch"] else 0.0
	var swing=action if g.task in ["melee","throw"] else 0.0
	var down=g.sprint_blend*0.65+reload_pose*0.83+g.hold_throw*0.5
	var pivot=Basis.from_euler(Vector3(-pitch+down-g.kick*1.8,-0.55*reload_pose+swing*0.6,-reload_pose*0.55+bend*0.13))
	var right=shoulder+pivot*Vector3(0.062,-0.145+0.15*ads,0.27-g.kick+0.2*swing)
	if g.hold_throw>0:
		right=right.lerp(shoulder+Vector3(-0.2,0.23,-0.13),g.hold_throw)
	if selected>=3:
		right.y-=0.11*(1-g.hold_throw)
	gun.transform=Transform3D(pivot,right)
	solve(8,right+Vector3(0,0,-0.045),Vector3(-0.6,-1,-0.1))
	var support=right+pivot*Vector3(0.052,-0.038,0.26 if selected<2 else 0.015)
	if selected>=3: support=sk.get_bone_global_pose(5).origin+Vector3(0.07,-0.29,0.34)
	support.y-=0.18*reload_pose
	solve(5,support,Vector3(0.35,-1,0))
	for i in [7,10]:
		sk.set_bone_pose_rotation(i,Quaternion.IDENTITY)
	var close=g.camera.position.distance_to(g.body.position+Vector3.UP*g.eye_height())<0.68
	model.visible=not g.first_person and not close
	gun.visible=model.visible and g.task not in ["heal","throw"]
	if not model.visible: sling.visible=false
	viewgun.visible=not model.visible and g.task not in ["heal","throw"] and ads<0.95
	viewgun.position=Vector3(0.22-ads*0.19,-0.24+0.08*ads-down*0.19+0.04*swing,-0.48+g.kick-0.27*swing)
	viewgun.rotation=Vector3(-down+g.kick+swing,PI+0.25*swing,0)
