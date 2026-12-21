extends Node3D

var g
var w
var targets=[]
var grenades=[]
const SPEED=[125.0,78.0,93.0]
const GRAVITY=Vector3(0,-10.0,0)
var bullets=[]
var last_impact=Vector3.ZERO
var last_drop=0.0
var smoke=[]
var dots=[]
var sounds={}
var elapsed=0.0
var hostile=false
var kills=0
var shots=0
var hits=0
var hit_timer=0.0
var lethal=false
var headshot=false
var number=0
var player_flash=0.0
var direction=0.0
var pool=[]
var channel=0

func setup(game):
	g=game
	w=g.world
	for i in 12:
		var p=AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	for fx in ["rifle","shotgun","pistol","click","metal","boom","step","heal","knife","ping"]:
		make_sound(fx)
	for p in [Vector3(0.63,0,-11),Vector3(-4.8,0,-7),Vector3(4.2,0,-13),Vector3(-7.4,0,-18),Vector3(8,0,-20),Vector3(2.2,0,-24),Vector3(8.4,0,6),Vector3(-9,0,5)]:
		add_target(p,targets.size())
	for i in 16:
		var dot=w.part(self,Vector3.ZERO,Vector3.ONE*0.06,"fffccc",6)
		dot.visible=false
		dots.append(dot)

func make_sound(kind):
	var rng=RandomNumberGenerator.new()
	rng.seed=kind.hash()
	var duration={"rifle":0.33,"shotgun":0.48,"pistol":0.29,"boom":0.86,"heal":0.36,"ping":0.2}.get(kind,0.12)
	var wave=AudioStreamWAV.new()
	wave.mix_rate=22050
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	var data=PackedByteArray()
	data.resize(int(22050*duration)*2)
	var low=0.0
	for i in data.size()/2:
		var t=i/22050.0
		var n=rng.randf_range(-1,1)
		low=lerpf(low,n,0.19)
		var v=0.0
		match kind:
			"click": v=sin(7600*t)*0.32+n*0.23
			"step": v=low*0.61+sin(420*t)*0.14
			"metal": v=sin(6100*t)*0.36+sin(9520*t)*0.25+n*0.16
			"ping": v=sin(8180*t)*0.3+sin(12320*t)*0.24
			"knife": v=low*sin(PI*t/duration)*2.0
			"heal": v=sin(3100*t+4200*t*t)*0.37
			_:
				var freq={"rifle":760,"shotgun":520,"pistol":1000,"boom":300}[kind]
				v=low*1.45+sin(freq*t+5*log(1+t*100))*0.42+n*exp(-t*33)*0.76
		data.encode_s16(i*2,int(clampf(v*exp(-5*t/duration),-1,1)*30300))
	wave.data=data
	sounds[kind]=wave

func sound(kind,db=-8.0):
	if DisplayServer.get_name()=="headless": return
	var p=pool[channel]
	channel=(channel+1)%pool.size()
	p.stream=sounds[kind]
	p.volume_db=db
	p.pitch_scale=randf_range(0.94,1.06)
	p.play()

func add_target(at,index):
	var root=Node3D.new()
	add_child(root)
	root.position=at
	var plates=[]
	for y in [0.88,1.61]:
		var head=y>1
		var size=Vector3(0.43,0.45,0.36) if head else Vector3(0.68,1.01,0.34)
		var body=w.solid(Vector3.ZERO,size)
		body.reparent(root,false)
		body.position.y=y
		body.collision_layer=2
		body.set_meta("target",index)
		body.set_meta("head",head)
		plates.append(w.part(root,body.position,size,"cc3726" if head else "263842"))
	w.part(root,Vector3(0,1.81,0),Vector3(0.73,0.065,0.64),"342f2e",8)
	w.part(root,Vector3(0,1.92,0),Vector3(0.48,0.2,0.43),"403737",8)
	w.part(root,Vector3(0,1.65,0.191),Vector3(0.32,0.09,0.04),"ffe09b")
	for side in [-1,1]:
		w.part(root,Vector3(side*0.18,0.23,0),Vector3(0.13,0.46,0.18),"443733")
		w.part(root,Vector3(side*0.38,1.16,0),Vector3(0.14,0.39,0.34),"c84b29")
	for j in 3:
		w.part(root,Vector3(0,1.08,0.18+j*0.015),Vector3(0.53-0.17*j,0.024,0.53-0.17*j),"ffedbd" if j%2 else "f34625",12,Vector3(PI/2,0,0))
	targets.append({"root":root,"origin":at,"hp":100,"respawn":0.0,"plates":plates,"delay":2.0+index*0.32,"flash":0.0,"move":0 if index%3==0 else 1.7})

func reset():
	kills=0
	hits=0
	shots=0
	player_flash=0
	hit_timer=0
	for t in targets:
		t.respawn=0.01
		t.hp=0
		t.delay=2+randf()*2
	for n in grenades+smoke:
		n.node.queue_free()
	grenades.clear()
	bullets.clear()
	last_drop=0.0
	smoke.clear()

func ray(a,b,mask=3):
	var query=PhysicsRayQueryParameters3D.create(a,b,mask,[g.body.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

func beam(a,b,color,width=0.013):
	var len=a.distance_to(b)
	if len<0.01: return
	var line=w.part(self,(a+b)*0.5,Vector3(width,width,len),color)
	line.look_at(b,Vector3.UP if absf((b-a).normalized().y)<0.99 else Vector3.RIGHT)
	var tween=create_tween()
	tween.tween_interval(0.058)
	tween.tween_callback(line.queue_free)

func particles(at,count,large=false):
	for i in count:
		var radius=randf_range(0.03,0.095)*(9 if large else 1)
		var spark=w.part(self,at,Vector3.ONE*radius,["ffbc38","ff6c22","ffe6a0","ae7352"][i%4],5)
		var end=at+Vector3(randf_range(-1,1),randf_range(-0.1,1.5),randf_range(-1,1))*(2.1 if large else 0.37)
		var tween=create_tween()
		var time=randf_range(0.15,0.33)*(2 if large else 1)
		tween.tween_property(spark,"position",end,time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(spark,"scale",Vector3.ONE*0.001,time)
		tween.tween_callback(spark.queue_free)

func damage_target(index,amount,head=false):
	var t=targets[index]
	if t.hp<=0: return
	t.hp-=amount
	t.flash=0.11
	number=amount
	headshot=head
	hit_timer=0.28
	lethal=t.hp<=0
	if lethal:
		kills+=1
		t.respawn=3.4
		for child in t.root.get_children():
			if child is StaticBody3D: child.collision_layer=0
		sound("ping")
	else:
		sound("metal",-13)

func impact(hit,power,group):
	var target=hit.collider
	if target.has_meta("target"):
		if not group.is_empty() and not group.hit:
			group.hit=true
			hits+=1
		var head=target.get_meta("head")
		damage_target(target.get_meta("target"),power*(2 if head else 1),head)
	particles(hit.position,3)

func shoot(slot):
	var eye=g.body.position+Vector3.UP*g.eye_height()+g.body.basis.x*g.lean*0.28
	var basis=g.camera.global_basis
	var aim=g.range_point
	if slot==5:
		sound("knife")
		var contact=ray(eye,eye+eye.direction_to(aim)*1.95)
		if not contact.is_empty(): impact(contact,100,{})
		return
	shots+=1
	var quiet=g.gear.has("silencer",slot)
	sound(["rifle","shotgun","pistol"][slot],-21 if quiet else -8)
	# Both cameras share one physical barrel. Viewmodel offsets never change the shot.
	var muzzle=g.rig.barrel.global_position
	var group={"hit":false}
	var blocked=ray(eye,muzzle)
	if not blocked.is_empty():
		impact(blocked,[36,15,53][slot],group)
		return
	if not quiet:
		particles(g.rig.muzzle.global_position if g.rig.viewgun.visible else muzzle,3)
	var center=muzzle.direction_to(aim)
	if center.dot(-basis.z)<0.2: center=-basis.z
	var spread=g.spread()
	if slot==1: spread+=0.047*(0.55 if g.gear.has("choke",slot) else 1.0)
	for i in (9 if slot==1 else 1):
		var jitter=Vector2.from_angle(randf()*TAU)*sqrt(randf())*spread
		var dir=(center+basis.x*jitter.x+basis.y*jitter.y).normalized()
		bullets.append({"p":muzzle,"v":dir*SPEED[slot],"elapsed":0.0,"power":[36,15,53][slot],"group":group})

func move_bullets(dt):
	# Sweep each curved path in short segments, including between physics frames.
	for i in range(bullets.size()-1,-1,-1):
		var shot=bullets[i]
		var next=shot.p+shot.v*dt+GRAVITY*(0.5*dt*dt)
		var contact=ray(shot.p,next)
		if not contact.is_empty():
			var fraction=shot.p.distance_to(contact.position)/maxf(0.00001,shot.p.distance_to(next))
			last_impact=contact.position
			last_drop=5.0*pow(shot.elapsed+dt*fraction,2)
			beam(shot.p,contact.position,"ffcc68",0.012)
			impact(contact,shot.power,shot.group)
			bullets.remove_at(i)
			continue
		beam(shot.p,shot.p.lerp(next,0.65),"ffdf89",0.009)
		shot.p=next
		shot.v+=GRAVITY*dt
		shot.elapsed+=dt
		if shot.elapsed>1.9: bullets.remove_at(i)

func launch():
	var start=g.body.position+Vector3.UP*g.eye_height()
	var vel=-g.camera.global_basis.z*15+Vector3.UP*4.3
	return [start,vel]

func prediction(on):
	var p=launch()
	var pos=p[0]
	var vel=p[1]
	for dot in dots:
		dot.visible=on
		if not on: continue
		var next=pos+vel*0.105+Vector3.DOWN*0.055
		if not ray(pos,next,1).is_empty():
			on=false
			dot.visible=false
		dot.position=next
		pos=next
		vel.y-=1.05

func toss(slot,fuse):
	var p=launch()
	var n=g.gear.models.place(self,"ammo"+str(slot),p[0])
	grenades.append({"node":n,"vel":p[1],"ttl":fuse,"slot":slot})
	sound("knife")

func explode(p,slot):
	if slot==4:
		var cloud=Node3D.new()
		add_child(cloud)
		cloud.position=p
		for j in 15:
			var s=randf_range(2.5,4.8)
			var puff=w.part(cloud,Vector3(randf_range(-1.8,1.8),randf_range(0,1.4),randf_range(-1.8,1.8)),Vector3.ONE*s,"bdc7c3" if j%2 else "e3dfcd",7)
			puff.rotation=Vector3(randf(),randf(),randf())
		cloud.scale=Vector3.ONE*0.1
		smoke.append({"node":cloud,"ttl":10.0})
		sound("knife")
		return
	sound("boom",-3)
	particles(p,40,true)
	for i in targets.size():
		var t=targets[i]
		var aim=t.root.position+Vector3.UP
		if aim.distance_to(p)<6 and ray(p,aim,1).is_empty():
			damage_target(i,int((6-aim.distance_to(p))*37))
	var center=g.body.position+Vector3.UP*0.65
	if center.distance_to(p)<6 and ray(p,center,1).is_empty():
		hurt(p,int((6-center.distance_to(p))*22))

func hurt(from,amount,head=false):
	if g.hp<=0: return
	g.hp=maxi(0,g.hp-g.gear.protect(amount,head))
	player_flash=0.45
	var dir=g.body.to_local(from)
	direction=atan2(dir.x,-dir.z)
	if g.task=="heal": g.cancel()
	if g.hp==0: g.die()

func update(dt):
	elapsed+=dt
	move_bullets(dt)
	hit_timer=maxf(0,hit_timer-dt)
	player_flash=maxf(0,player_flash-dt)
	for item in grenades.duplicate():
		item.ttl-=dt
		item.node.rotate_x(dt*minf(9.0,item.vel.length()))
		item.vel.y-=10.0*dt
		var at=item.node.position
		var hit=ray(at,at+item.vel*dt,1)
		if hit.is_empty():
			item.node.position+=item.vel*dt
		else:
			item.node.position=hit.position+hit.normal*0.07
			item.vel=item.vel.bounce(hit.normal)*0.42
		if item.ttl<=0:
			explode(item.node.position,item.slot)
			item.node.queue_free()
			grenades.erase(item)
	for c in smoke.duplicate():
		c.ttl-=dt
		c.node.scale=Vector3.ONE*clampf(minf(c.ttl,10-c.ttl),0.01,1)
		if c.ttl<=0:
			c.node.queue_free()
			smoke.erase(c)
	for i in targets.size():
		var t=targets[i]
		var root=t.root
		if t.hp<=0:
			root.rotation.x=move_toward(root.rotation.x,-PI/2,dt*8)
			t.respawn-=dt
			if t.respawn>0: continue
			root.rotation.x=0
			t.hp=100
			for child in root.get_children():
				if child is StaticBody3D: child.collision_layer=2
		root.position.x=t.origin.x+t.move*sin(elapsed*0.87+i*1.6)
		var head=randf()<0.24
		var joint=4 if head else 2
		var point=g.rig.sk.to_global(g.rig.sk.get_bone_global_pose(joint).origin)+Vector3.UP*(0.1 if head else 0.04)
		var start=root.position+Vector3.UP*1.25
		var offset=point-start
		root.rotation.y=atan2(offset.x,offset.z)
		t.flash=maxf(0,t.flash-dt)
		t.plates[1].material_override=w.mat("ffe2a0" if t.flash>0 else "cc3726")
		if not hostile or g.hp<=0: continue
		t.delay-=dt
		if t.delay>0 or offset.length()>24: continue
		t.delay=randf_range(2.4,4.4)
		if not ray(start,point,1).is_empty(): continue
		var hidden=false
		for c in smoke:
			if Geometry3D.get_closest_point_to_segment(c.node.position,start,point).distance_to(c.node.position)<3.2:
				hidden=true
		if hidden: continue
		var hit=randf()<clampf(0.84-g.body.velocity.length()*0.06-offset.length()*0.014-g.prone*0.22,0.12,0.8)
		beam(start,point if hit else point+Vector3(1,0.8,0),"ff6530",0.028)
		sound("pistol",-21)
		if hit: hurt(start,randi_range(5,10)*(2 if head else 1),head)
