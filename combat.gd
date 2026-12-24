extends Node3D

var g
var w
var targets=[]
var grenades=[]
const SMOKE_TIME=30.0
var last_zone=""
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
var spatial=[]
var next_spatial=0
var noise_radius=0.0
var noise_time=0.0
var noise_name=""
var detected_time=0.0
var detected_at=[]
var last_noise=Vector3.ZERO

func setup(game):
	g=game
	w=g.world
	if g.survival:
		detected_at.resize(w.receivers.size())
		detected_at.fill(0.0)
	for i in 12:
		var p=AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
		var emitter=AudioStreamPlayer3D.new()
		add_child(emitter)
		spatial.append(emitter)
	for fx in ["click","metal","boom","step","heal","swing","ping","jump","land","drink","splash"]:
		make_sound(fx)
	sounds.merge(preload("res://gun_audio.gd").bank())
	for p in [] if g.survival else [Vector3(0.63,0,-11),Vector3(-4.8,0,-7),Vector3(4.2,0,-13),Vector3(-7.4,0,-18),Vector3(8,0,-20),Vector3(2.2,0,-24),Vector3(8.4,0,6),Vector3(-9,0,5)]:
		add_target(p,targets.size())
	for i in 16:
		var dot=w.part(self,Vector3.ZERO,Vector3.ONE*0.06,"fffccc",6)
		dot.visible=false
		dots.append(dot)

func make_sound(kind):
	var rng=RandomNumberGenerator.new()
	rng.seed=kind.hash()
	var duration={"boom":0.86,"heal":0.36,"ping":0.2,"jump":0.2,"land":0.28,"swing":0.3,"drink":0.32,"splash":0.28}.get(kind,0.12)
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
			"swing": v=low*sin(PI*t/duration)*3.5
			"jump": v=low*0.84+sin(370*t+1500*t*t)*0.13
			"land": v=low*1.21+sin(560*t-1100*t*t)*0.41
			"drink": v=n*0.28+sin(9800*t)*0.22+low*0.21
			"splash": v=n*0.19+low*1.28
			"heal": v=sin(3100*t+4200*t*t)*0.37
			"boom": v=low*1.45+sin(300*t+5*log(1+t*100))*0.42+n*exp(-t*33)*0.76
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

# The same obstruction and distance calculation drives sound and detection.
func loudness(source,listener,radius):
	var d=source.distance_to(listener)
	if d>=radius: return 0.0
	if d>0.2 and not ray(source,listener,1).is_empty(): radius*=0.45
	return clampf(1.0-d/radius,0.0,1.0)

func world_sound(fx,at,radius,db):
	var strength=loudness(at,g.body.position+Vector3.UP*g.eye_height(),radius)
	if strength<=0 or DisplayServer.get_name()=="headless": return
	var p=spatial[next_spatial]
	next_spatial=(next_spatial+1)%spatial.size()
	p.global_position=at
	p.stream=sounds[fx]
	p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size=8.0
	p.max_distance=300.0
	p.volume_db=db+linear_to_db(strength*strength)
	p.pitch_scale=randf_range(0.96,1.04)
	p.play()

func emit_noise(fx,label,radius,db):
	sound(fx,db)
	var at=g.body.position+Vector3.UP*g.eye_height()*0.8
	if noise_time<=0 or radius>=noise_radius:
		noise_name=label
		noise_radius=radius
		noise_time=1.25 if radius>50 else 0.76
		last_noise=at
	if g.survival:
		for i in w.receivers.size():
			if loudness(at,w.receivers[i],radius)>0:
				detected_at[i]=2.0
				detected_time=2.0
	else:
		for t in targets:
			if t.hp<=0: continue
			var strength=loudness(at,t.root.position+Vector3.UP*1.5,radius)
			if strength<=0: continue
			t.alert=1.6
			detected_time=1.6
			if hostile and t.delay>1.5: t.delay=1.5-0.6*strength

func hitbox(root,index,center,size,zone):
	var body=w.solid(Vector3.ZERO,size)
	body.reparent(root,false)
	body.position=center
	body.collision_layer=2
	body.set_meta("target",index)
	body.set_meta("zone",zone)

func add_target(at,index):
	var root=Node3D.new()
	add_child(root)
	root.position=at
	var plates=[]
	for y in [0.88,1.61]:
		var head=y>1
		var size=Vector3(0.43,0.45,0.36) if head else Vector3(0.68,1.01,0.34)
		var center=Vector3.UP*y
		hitbox(root,index,center,size,0 if head else 1)
		plates.append(w.part(root,center,size,"cc3726" if head else "263842"))
	w.part(root,Vector3(0,1.81,0),Vector3(0.73,0.065,0.64),"342f2e",8)
	w.part(root,Vector3(0,1.92,0),Vector3(0.48,0.2,0.43),"403737",8)
	w.part(root,Vector3(0,1.65,0.191),Vector3(0.32,0.09,0.04),"ffe09b")
	for side in [-1,1]:
		hitbox(root,index,Vector3(side*0.18,0.19,0),Vector3(0.13,0.38,0.18),2)
		hitbox(root,index,Vector3(side*0.395,1.16,0),Vector3(0.11,0.39,0.34),2)
		w.part(root,Vector3(side*0.18,0.23,0),Vector3(0.13,0.46,0.18),"443733")
		w.part(root,Vector3(side*0.38,1.16,0),Vector3(0.14,0.39,0.34),"c84b29")
	for j in 3:
		w.part(root,Vector3(0,1.08,0.18+j*0.015),Vector3(0.53-0.17*j,0.024,0.53-0.17*j),"ffedbd" if j%2 else "f34625",12,Vector3(PI/2,0,0))
	targets.append({"root":root,"origin":at,"hp":100,"respawn":0.0,"plates":plates,"alert":0.0,"delay":2.0+index*0.32,"flash":0.0,"move":0 if index%3==0 else 1.7})

func reset():
	noise_time=0
	noise_radius=0
	detected_time=0
	detected_at.fill(0.0)
	for p in spatial: p.stop()
	kills=0
	hits=0
	shots=0
	player_flash=0
	hit_timer=0
	for t in targets:
		t.alert=0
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

func beam(a,b,color,width=0.004):
	var len=a.distance_to(b)
	if len<0.01: return
	var line=w.part(self,(a+b)*0.5,Vector3(width,width,len),color)
	line.look_at(b,Vector3.UP if absf((b-a).normalized().y)<0.99 else Vector3.RIGHT)
	var tween=create_tween()
	tween.tween_interval(0.024)
	tween.tween_callback(line.queue_free)

func particles(at,count,large=false):
	for i in count:
		var radius=randf_range(0.03,0.095)*(9 if large else 0.38)
		var spark=w.part(self,at,Vector3.ONE*radius,["ffbc38","ff6c22","ffe6a0","ae7352"][i%4],5)
		var end=at+Vector3(randf_range(-1,1),randf_range(-0.1,1.5),randf_range(-1,1))*(2.1 if large else 0.14)
		var tween=create_tween()
		var time=randf_range(0.15,0.33)*(2 if large else 0.34)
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
	if target.has_meta("peer"):
		var zone=int(target.get_meta("zone"))
		g.net.send({"op":"hit","target":target.get_meta("peer"),"seq":group.seq,"zone":zone})
		number=power[zone]
		last_zone=["ĐẦU","THÂN","TAY CHÂN"][zone]
		hit_timer=0.28
		headshot=zone==0
		sound("metal",-13)
	elif target.has_meta("target"):
		if group.has("hit") and not group.hit:
			group.hit=true
			hits+=1
		var zone=target.get_meta("zone")
		last_zone=["ĐẦU","THÂN","TAY CHÂN"][zone]
		damage_target(target.get_meta("target"),power[zone],zone==0)
	particles(hit.position,3)

func slash():
	emit_noise("swing","CHÉM",9.0,-9)
	var seq=g.net.shot(g.gear.models.current("melee"),false) if g.online else 0
	var origin=g.body.position+Vector3.UP*(g.eye_height()-0.19)
	var basis=Basis(Vector3.UP,g.yaw)
	# Sweep out from the centre so a target cannot be hit twice in one swing.
	for angle in [0,10,-10,20,-20,30,-30,40,-40,50,-50]:
		var forward=basis*Basis(Vector3.UP,deg_to_rad(angle))*Basis(Vector3.RIGHT,g.pitch)*Vector3.FORWARD
		var contact=ray(origin,origin+forward*1.95)
		if contact.is_empty() or not (contact.collider.has_meta("target") or contact.collider.has_meta("peer")): continue
		impact(contact,[100,100,100],{"seq":seq})
		return

func report(key,quiet):
	if quiet: return "suppressed"
	if key in g.Weapons.AIRDROP: return "sniper"
	if g.Weapons.family(key)==0 and g.Weapons.get_stats(key).pool==2: return "smg"
	return ["rifle","shotgun","pistol"][g.Weapons.family(key)]

func shoot(slot):
	var eye=g.body.position+Vector3.UP*g.eye_height()+g.body.basis.x*g.lean*0.28
	var basis=g.camera.global_basis
	var aim=g.range_point
	shots+=1
	var profile=g.profile(slot)
	var quiet=g.gear.has("silencer",slot)
	var family=g.gear.family(slot)
	var radius=[235.0,185.0,120.0][family]*(0.32 if quiet else 1.0)
	emit_noise(report(g.gear.guns[slot],quiet),"GIẢM THANH" if quiet else "TIẾNG SÚNG",radius,-19 if quiet else -6)
	# Both cameras share one physical barrel. Viewmodel offsets never change the shot.
	var muzzle=g.rig.barrel.global_position
	var group={"hit":false}
	if g.online: group.seq=g.net.shot(g.gear.guns[slot],quiet)
	var blocked=ray(eye,muzzle)
	if not blocked.is_empty():
		impact(blocked,profile.damage,group)
		return
	if not quiet:
		particles(g.rig.muzzle.global_position if g.rig.viewgun.visible else muzzle,3)
	var center=muzzle.direction_to(aim)
	if center.dot(-basis.z)<0.2: center=-basis.z
	var spread=g.spread()
	if family==g.Weapons.SHOTGUN: spread+=0.047*(0.55 if g.gear.has("choke",slot) else 1.0)
	for i in (9 if family==g.Weapons.SHOTGUN else 1):
		var jitter=Vector2.from_angle(randf()*TAU)*sqrt(randf())*spread
		var dir=(center+basis.x*jitter.x+basis.y*jitter.y).normalized()
		bullets.append({"p":muzzle,"v":dir*profile.speed,"elapsed":0.0,"power":profile.damage,"group":group})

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
			beam(shot.p.lerp(contact.position,0.69),contact.position,"ffcc68")
			impact(contact,shot.power,shot.group)
			bullets.remove_at(i)
			continue
		beam(shot.p,shot.p.lerp(next,0.26),"ffdf89",0.0035)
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
	for i in dots.size():
		var dot=dots[i]
		dot.visible=on
		if not on: continue
		if g.pin_out and (i+1)*0.105>g.FUSE-g.cooking-g.RELEASE_AT:
			dot.visible=false
			on=false
			continue
		var next=pos+vel*0.105+Vector3.DOWN*0.055
		if not ray(pos,next,1).is_empty():
			on=false
			dot.visible=false
		dot.position=next
		pos=next
		vel.y-=1.05

func toss(slot,fuse,start,velocity):
	var n=g.gear.models.place(self,"ammo"+str(slot),start)
	grenades.append({"node":n,"vel":velocity,"ttl":fuse,"slot":slot})
	sound("swing")

func explode(p,slot,remote=false,ally=false):
	if g.online and not remote: g.net.send({"op":"blast","pos":g.net.xyz(p),"smoke":slot==4})
	if slot==4:
		var cloud=Node3D.new()
		add_child(cloud)
		cloud.position=p
		for j in 15:
			var s=randf_range(2.5,4.8)
			var puff=w.part(cloud,Vector3(randf_range(-1.8,1.8),randf_range(0,1.4),randf_range(-1.8,1.8)),Vector3.ONE*s,"bdc7c3" if j%2 else "e3dfcd",7)
			puff.rotation=Vector3(randf(),randf(),randf())
		cloud.scale=Vector3.ONE*0.1
		smoke.append({"node":cloud,"ttl":SMOKE_TIME})
		sound("swing")
		return
	last_zone=""
	world_sound("boom",p,300.0,-3)
	particles(p,40,true)
	for i in targets.size():
		var t=targets[i]
		var aim=t.root.position+Vector3.UP
		if aim.distance_to(p)<6 and ray(p,aim,1).is_empty():
			damage_target(i,int((6-aim.distance_to(p))*37))
	var center=g.body.position+Vector3.UP*0.65
	if not g.online and not ally and center.distance_to(p)<6 and ray(p,center,1).is_empty():
		hurt(p,int((6-center.distance_to(p))*22))

func hurt(from,amount,head=false):
	if g.hp<=0: return
	if not g.online: g.hp=maxi(0,g.hp-g.gear.protect(amount,head))
	player_flash=0.45
	var dir=g.body.to_local(from)
	direction=atan2(dir.x,-dir.z)
	if g.task in ["heal","drink"]: g.cancel()
	if g.hp==0: g.die()

func update(dt):
	elapsed+=dt
	noise_time=maxf(0,noise_time-dt)
	detected_time=maxf(0,detected_time-dt)
	for i in detected_at.size(): detected_at[i]=maxf(0,detected_at[i]-dt)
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
		c.node.scale=Vector3.ONE*clampf(minf(c.ttl/2.0,SMOKE_TIME-c.ttl),0.01,1)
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
		t.alert=maxf(0,t.alert-dt)
		t.plates[0].material_override=w.mat("ef982b" if t.alert>0 else "263842")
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
		beam(start,point if hit else point+Vector3(1,0.8,0),"ff6530",0.005)
		world_sound("pistol",start,120.0,-18)
		if hit: hurt(start,randi_range(5,10)*(2 if head else 1),head)
