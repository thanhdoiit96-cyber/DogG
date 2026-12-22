extends Node3D

var palette = {}
var shapes = {}
var batches = {}
var rand = RandomNumberGenerator.new()
var supply = Vector3(-3.4,0,1.6)
var wheel: Node3D
var beacon: Node3D

func mat(color):
	if not palette.has(color):
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(color)
		m.roughness = 0.93
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		palette[color] = m
	return palette[color]

func mesh_for(sides):
	if not shapes.has(sides): shapes[sides]=make_mesh(sides)
	return shapes[sides]

func make_mesh(sides):
	if sides == 0:
		var cube = BoxMesh.new()
		cube.size = Vector3.ONE
		return cube
	var cyl = CylinderMesh.new()
	cyl.radial_segments = abs(sides)
	cyl.rings = 0
	cyl.top_radius = 0.5 if sides > 0 else 0.12
	cyl.bottom_radius = 0.5
	cyl.height = 1
	var surface=SurfaceTool.new()
	surface.create_from(cyl,0)
	surface.deindex()
	var vertices=surface.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	surface.clear()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for v in vertices: surface.add_vertex(v)
	surface.generate_normals()
	return surface.commit()

func part(parent, at, size, color, sides=0, rot=Vector3.ZERO):
	var obj = MeshInstance3D.new()
	obj.mesh = mesh_for(sides)
	obj.material_override = mat(color)
	parent.add_child(obj)
	obj.transform = Transform3D(Basis.from_euler(rot).scaled_local(size),at)
	return obj

func piece(at, size, color, sides=0, rot=Vector3.ZERO):
	var key = [color,sides]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(Basis.from_euler(rot).scaled_local(size),at))

func bake():
	for key in batches:
		var group = MultiMeshInstance3D.new()
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_for(key[1])
		var transforms = batches[key]
		mm.instance_count = transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i,transforms[i])
		group.multimesh = mm
		group.material_override = mat(key[0])
		add_child(group)
	batches.clear()

func solid(at, size, vault=false):
	var body = StaticBody3D.new()
	var hit = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	hit.shape = box
	body.add_child(hit)
	add_child(body)
	body.position = at
	if vault:
		body.add_to_group("vault")
		body.set_meta("height",at.y+size.y/2.0)
	return body

func lighting():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky = ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("187dbc")
	sky.sky_horizon_color = Color("ffebc3")
	sky.sky_curve = 0.155
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.sun_angle_max = 6.0
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("c3d7fa")
	e.ambient_light_energy = 0.52
	e.fog_enabled = true
	e.fog_light_color = Color("ffd6a2")
	e.fog_density = 0.0038
	e.fog_sky_affect = 0.02
	env.environment = e
	env.name="Sky"
	add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-38,0)
	sun.light_color = Color("fff0d2")
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65
	sun.shadow_bias = 0.035
	add_child(sun)

func _ready():
	rand.seed = 412
	lighting()
	solid(Vector3(0,-0.2,0),Vector3(260,0.4,260))
	piece(Vector3(0,-0.105,0),Vector3(260,0.2,260),"c28b56")
	for i in 38:
		var pos = Vector3(sin(i*2.4),0,cos(i*2.4))*rand.randf_range(55,90)
		var h = rand.randf_range(4,19)
		var width = rand.randf_range(10,29)
		for j in 4:
			var w = width*(1.5-j*0.19)
			piece(pos+Vector3.UP*h*[0.08,0.38,0.76,0.98][j],Vector3(w,h*[0.44,0.39,0.49,0.1][j],w*0.86),["c66f47","a1402d","b34d31","db7244"][j],7,Vector3(0,i,0))
		piece(pos*0.75,Vector3(width*1.45,h*0.79,width*1.5),"ad5035",-7,Vector3(0.08,i,0.19))
	for i in 22:
		var p = Vector3(sin(i*0.92)*92,rand.randf_range(22,38),cos(i*0.92)*92)
		for j in 4:
			piece(p+Vector3(j*3,rand.randf_range(-1,1),0),Vector3(12,rand.randf_range(1,4),6),"fff6dc",7)
	for i in 1150:
		var p = Vector3(rand.randf_range(-36,36),0,rand.randf_range(-32,27))
		var s = rand.randf_range(0.12,1.8)
		piece(p,Vector3(s,0.003,s*0.43),["b67d4c","ce9864","bc8450"][i%3],6,Vector3(0,i,0))
		if abs(p.x)<10 and p.z>-18 and p.z<5:
			continue
		if i%17==0:
			cactus(p,rand.randf_range(0.6,1.4))
		elif i%3==0:
			piece(p,Vector3(s*0.46,s*0.38,s*0.36),"bd714c",-6,Vector3(0.1,i,0.2))
		elif i%2==0:
			for k in 3:
				piece(p+Vector3(0,0.13,0),Vector3(0.11,0.42,0.09),"bf8536",-4,Vector3(k*0.34,i,k-1))
	for side in [-1,1]:
		for i in range(-7,8):
			var p = Vector3(i*4,0,side*28)
			fence(p,false)
			fence(Vector3(side*28,0,i*4),true)
		solid(Vector3(0,3,side*28),Vector3(57,6,0.25))
		solid(Vector3(side*28,3,0),Vector3(0.25,6,57))
		for i in range(-4,6):
			piece(Vector3(side*2.5,0.005,-i*2),Vector3(0.064,0.009,1.23),"ffdf9d")
		for i in range(3):
			var p = Vector3(side*(6+i*3),0,-3.8-i*5)
			flag(p)
	for v in [Vector3(-2.6,0,-3.6),Vector3(3.5,0,-6.8),Vector3(-7,0,-10),Vector3(8,0,2),Vector3(4,0,7),Vector3(-4,0,8),Vector3(0,0,-18)]:
		crate(v)
		if abs(v.x)>3:
			crate(v+Vector3.RIGHT*1.35)
			crate(v+Vector3.UP*1.04)
	crate(supply)
	beacon = Node3D.new()
	add_child(beacon)
	beacon.position = supply+Vector3.UP*1.5
	part(beacon,Vector3.ZERO,Vector3(0.56,0.56,0.56),"197766",4,Vector3(0,0,0.785))
	for z in [-0.28,0.28]:
		for a in [0,1]:
			part(beacon,Vector3(0,0,z),Vector3(0.3,0.09,0.05),"ffffdc",0,Vector3(0,0,PI*0.5*a))
	tower(Vector3(-13,0,-21))
	for i in 7:
		piece(Vector3(0,0.006,-10-i*2.4),Vector3(1.8,0.01,0.055),"ffdf9d")
	bake()

func cactus(p,s):
	piece(p+Vector3.UP*s,Vector3(0.36,2,0.36)*s,"407963",7)
	for side in [-1,1]:
		var q = p+Vector3(0.39*side,0.94+side*0.22,0)*s
		piece(q,Vector3(0.7,0.24,0.24)*s,"33695b",6,Vector3(0,0,0.15*side))
		piece(q+Vector3(0.22*side,0.28,0)*s,Vector3(0.24,0.7,0.24)*s,"498867",6)
		if side==1:
			piece(q+Vector3(0.22,0.68,0)*s,Vector3(0.15,0.11,0.15)*s,"f04e32",5)
	if abs(p.x)<28 and abs(p.z)<28:
		solid(p+Vector3.UP*s,Vector3(0.42,2,0.42)*s)

func fence(p,along):
	piece(p+Vector3.UP*0.62,Vector3(0.18,1.35,0.18),"794733")
	for y in [0.48,1.02]:
		piece(p+Vector3.UP*y,Vector3(0.11,0.16,4.03) if along else Vector3(4.03,0.16,0.11),"99583b")

func flag(p):
	piece(p+Vector3.UP*1.9,Vector3(0.09,3.8,0.09),"483834",6)
	for i in 3:
		piece(p+Vector3(0.26+i*0.45,3.38,0.09*(i%2)),Vector3(0.5,0.7-i*0.17,0.04),"e83d25" if i!=1 else "fff2ce",0,Vector3(0,0.23 if i==1 else -0.23,0))

func crate(p):
	solid(p+Vector3.UP*0.52,Vector3(1.34,1.04,1.15),p.y<0.1)
	piece(p+Vector3.UP*0.51,Vector3(1.29,1,1.1),"aa6539")
	for sign_x in [-1,1]:
		for sign_z in [-1,1]:
			piece(p+Vector3(sign_x*0.595,0.52,sign_z*0.52),Vector3(0.15,1.04,0.14),"633f30")
		for y in [0.09,0.94]:
			piece(p+Vector3(0,y,sign_x*0.56),Vector3(1.34,0.15,0.075),"d69654")
		piece(p+Vector3(0,0.5,sign_x*0.56),Vector3(1.39,0.115,0.06),"e3a663",0,Vector3(0,0,0.57))
		piece(p+Vector3(sign_x*0.48,0.52,0),Vector3(0.06,1.05,1.16),"404249")

func tower(p):
	for x in [-1,1]:
		for z in [-1,1]:
			piece(p+Vector3(x,3,z),Vector3(0.21,6.6,0.21),"573731",0,Vector3(-z*0.13,0,x*0.13))
		piece(p+Vector3(0,3,x),Vector3(0.15,5,0.15),"864532",0,Vector3(0,0,0.42*x))
	piece(p+Vector3.UP*6.3,Vector3(2,1.1,1.8),"af4831")
	wheel=Node3D.new()
	add_child(wheel)
	wheel.position=p+Vector3(0,6.8,1.1)
	for i in 12:
		var a = i*PI/6
		part(wheel,Vector3(-sin(a),cos(a),0)*1.43,Vector3(0.42,2.3,0.08),"e7c79a",0,Vector3(0.29,0,a))
	part(wheel,Vector3.ZERO,Vector3(0.81,0.42,0.81),"933826",10,Vector3(PI/2,0,0))
	solid(p+Vector3.UP*3,Vector3(2,6,2))

func _process(delta):
	wheel.rotate_z(delta*0.44)
	beacon.rotate_y(delta*1.4)
