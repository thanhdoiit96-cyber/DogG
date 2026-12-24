extends Node3D

# Supply flight. The payload only becomes lootable after touchdown.
const SITES=[Vector3(-5.45,0,-5.1),Vector3(5.4,0,-2.9),Vector3(-1.7,0,-8.7)]
const FLIGHT=13.0
var site=0
var landing=Vector3.ZERO
var phase="waiting"
var timer=0.0
var chute=Node3D.new()
var case_mesh=Node3D.new()
var smoke=[]
var obstacle
var g
var stock=[]
var clock=0.0
var smoke_active=false

func setup(game):
	g=game
	var w=g.world
	add_child(case_mesh)
	add_child(chute)
	w.part(case_mesh,Vector3(0,0.58,0),Vector3(1.55,1.12,1.33),"b64524")
	for side in [-1,1]:
		w.part(case_mesh,Vector3(0,0.58,0.678*side),Vector3(0.5,0.52,0.036),"ffcb61",0,Vector3(0,0,PI*0.25))
		w.part(case_mesh,Vector3(0,0.58,0.704*side),Vector3(0.24,0.25,0.032),"42271c",0,Vector3(0,0,PI*0.25))
		w.part(case_mesh,Vector3(0.54*side,0.63,0),Vector3(0.104,1.29,1.46),"243441")
		w.part(case_mesh,Vector3(0,0.63,0.4*side),Vector3(1.63,1.29,0.094),"243441")
	for y in [0.09,1.09]:
		w.part(case_mesh,Vector3(0,y,0),Vector3(1.6,0.16,1.37),"803622")
	w.part(case_mesh,Vector3(0,1.18,0),Vector3(1.58,0.13,1.4),"ffac43")
	obstacle=w.solid(Vector3(0,-8,0),Vector3(1.62,1.25,1.46))
	# Alternating fabric panels on a shallow dome, with suspended lines.
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var angle=i*TAU/16.0
		var next=(i+1)*TAU/16.0
		var a=Vector3(cos(angle),0,sin(angle))
		var b=Vector3(cos(next),0,sin(next))
		var tint=Color("f18c30") if i%4<2 else Color("fff1c4")
		for j in 4:
			var t=j*PI/8
			var u=(j+1)*PI/8
			var band=Vector3.UP*(5.5+cos(t)*1.28)
			var rim=Vector3.UP*(5.5+cos(u)*1.28)
			var p=band+a*sin(t)*2.62
			var q=band+b*sin(t)*2.62
			var r=rim+b*sin(u)*2.62
			var s=rim+a*sin(u)*2.62
			for v in ([p,r,s] if j==0 else [p,q,r,p,r,s]):
				surface.set_color(tint)
				surface.add_vertex(v)
		if i%2==0:
			var top=a*2.62+Vector3.UP*5.5
			var bottom=a*0.68+Vector3.UP*1.14
			var cord=w.part(chute,(top+bottom)/2,Vector3(0.017,0.017,top.distance_to(bottom)),"4b382d")
			cord.look_at(to_global(top),Vector3.UP)
	surface.generate_normals()
	var dome=MeshInstance3D.new()
	dome.mesh=surface.commit()
	var fabric=StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo=true
	fabric.cull_mode=BaseMaterial3D.CULL_DISABLED
	dome.material_override=fabric
	chute.add_child(dome)
	for i in 18:
		var puff=w.part(self,Vector3.ZERO,Vector3.ONE,"d84a28" if i%3 else "f17d32",7)
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.append(puff)
	reset()

func reset():
	site=0
	clock=0
	phase="waiting"
	timer=35.0 if g.survival else 3.0
	stock.clear()
	smoke_active=false
	obstacle.position=Vector3.DOWN*8
	visible=false
	for puff in smoke: puff.visible=false

func launch():
	if phase=="falling" or (phase=="landed" and not stock.is_empty()): return
	var available=g.survival
	for id in g.gear.RARE:
		if id not in g.gear.bag and id not in g.gear.ground: available=true
	if not available:
		timer=2.0
		return
	landing=SITES[site%SITES.size()]
	if g.online:
		landing=g.world.drops[0]
	elif g.survival:
		var rng=RandomNumberGenerator.new()
		rng.randomize()
		var previous=landing
		var candidates=[]
		for drop in g.world.drops:
			if previous.is_equal_approx(drop): continue
			candidates.append(drop)
		if candidates.is_empty(): candidates=g.world.drops
		landing=candidates[rng.randi_range(0,candidates.size()-1)]
	phase="falling"
	timer=FLIGHT
	visible=true
	chute.visible=true
	case_mesh.visible=true
	position=landing+Vector3(2,22,0)
	g.tell("HÒM TIẾP TẾ ĐANG RƠI")

func near():
	return phase=="landed" and g.body.position.distance_to(position)<2.62

func update(dt):
	clock+=dt
	timer-=dt
	if phase=="waiting":
		if timer<=0: launch()
		return
	if phase=="falling":
		var f=clampf(timer/FLIGHT,0,1)
		position=landing+Vector3(f*(2+sin(clock)*0.45),f*15+7*f*f,0)
		chute.rotation.z=sin(clock*1.8)*0.032
		case_mesh.rotation.z=sin(clock*2.4)*0.043*f
		if not g.online and timer<1.85 and g.body.position.distance_to(landing)<1.95:
			timer=1.85
			position.y=landing.y+2.4
			if g.note!="TRÁNH ĐIỂM RƠI" or g.note_time<=0: g.tell("TRÁNH ĐIỂM RƠI")
			return
		if timer<=0:
			phase="landed"
			timer=0
			chute.visible=false
			obstacle.position=position+Vector3.UP*0.625
			g.gear.fill_drop()
			smoke_active=not stock.is_empty()
			g.combat.sound("metal")
			g.tell("HÒM ĐÃ HẠ CÁNH")
		return
	if stock.is_empty():
		phase="waiting"
		timer=48.0
		site+=1
		smoke_active=false
		visible=false
		obstacle.position=Vector3.DOWN*8
		for puff in smoke: puff.visible=false
		return
	if not smoke_active:
		for puff in smoke: puff.visible=false
		return
	for i in smoke.size():
		var p=smoke[i]
		var f=fposmod(i/18.0+clock*0.19,1)
		p.visible=f<0.96
		var rise=1.8+10.5*f
		var drift=(0.35+f*1.05)
		p.position=Vector3(
			drift*sin(clock*0.52+f*TAU+i*0.71),
			rise,
			drift*cos(clock*0.43+f*TAU+i*0.53))
		p.scale=Vector3.ONE*(0.38+sin(PI*f)*1.28)
		p.rotation=Vector3(i*0.37,clock*(0.3+i*0.012),i*0.29)
