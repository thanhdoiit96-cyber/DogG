extends "res://desert.gd"

# Khe Gió. All terrain, road ribbons, collisions and map samples use the same grid.
const EDGE=600.0
const STEP=6
const GRID=200
const WATER=1.4
const SITES=[
	["Chợ Đồi",-48,0,14],["Bến Gỗ",-408,-336,23],["Trạm Sóng",-48,-336,49],
	["Xưởng Đông",384,-336,13],["Đồn Đá",-408,0,34],["Đồi Thông",384,0,26],
	["Nông Trại",-408,336,16],["Kho Nam",-48,336,12],["Cảng Cạn",384,336,17],
	["Thung Lũng",-228,168,10]]
const LANES=[-336,0,336]
const NORTH=[-408,-48,384]
var heights=PackedFloat32Array()
var spawns=[]
var spawn_angles=[]
var caches=[]
var drops=[]
var receivers=[]
var grass_cells={}
var grass_center=Vector2i(-100,-100)
var overview: ImageTexture
var blades=[]
var land_colors=[]
var biome=FastNoiseLite.new()
var stone=FastNoiseLite.new()
var builds=[]

func river(z):
	return 168+22*sin(z*0.014)+9*sin(z*0.028)

func elevation(x,z):
	var h=18+biome.get_noise_2d(x,z)*21+stone.get_noise_2d(x,z)*2.4
	h+=31*exp(-pow((x+260)/93.0,2)-pow((z+176)/140.0,2))
	h+=24*exp(-pow((x-345)/97.0,2)-pow((z-158)/98.0,2))
	h=maxf(h,4)
	for site in SITES:
		var d=Vector2(x-site[1],z-site[2]).length()
		if d<154: h=lerpf(site[3],h,smoothstep(57,154,d))
	var bank=absf(x-river(z))
	h=lerpf(1.02,h,smoothstep(12,102,bank))
	for lane in LANES:
		var distance=absf(z-lane)
		if distance<18 and bank<105:
			var bed=3.4 if bank>=26 else 1.02
			h=lerpf(bed,h,maxf(smoothstep(9,18,distance),smoothstep(39,105,bank)))
	return h

func floor_at(x,z):
	var px=clampf((x+EDGE)/STEP,0,GRID-0.001)
	var pz=clampf((z+EDGE)/STEP,0,GRID-0.001)
	var ix=floori(px)
	var iz=floori(pz)
	var idx=ix+iz*(GRID+1)
	var u=px-ix
	var v=pz-iz
	var a=heights[idx]
	var b=heights[idx+1]
	var c=heights[idx+GRID+1]
	var d=heights[idx+GRID+2]
	return a+(b-a)*u+(c-a)*v if u+v<=1 else d+(c-d)*(1-u)+(b-d)*(1-v)

func at(x,z):
	return Vector3(x,floor_at(x,z),z)

func road_gap(x,z):
	return minf(minf(absf(z),absf(absf(z)-336)),minf(absf(x+48),minf(absf(x+408),absf(x-384))))

func color_at(x,z,h):
	if h<1.42: return Color("338f9e")
	if h<3.2: return Color("c9b473")
	if h>42: return Color("88957d")
	var offset=biome.get_noise_2d(z,x)*78
	if x+offset< -255 and z+offset<65: return Color("ac974f")
	if x+offset>220 and z+offset>100: return Color("9fba61")
	if x+offset>210 or z+offset< -145: return Color("5f954f")
	return Color("87aa50")

func terrain():
	biome.seed=786
	biome.frequency=0.006
	biome.fractal_octaves=2
	stone.seed=193
	stone.frequency=0.022
	stone.fractal_octaves=2
	var vertices=PackedVector3Array()
	var colors=PackedColorArray()
	var normals=PackedVector3Array()
	var image=Image.create(GRID+1,GRID+1,false,Image.FORMAT_RGB8)
	for j in GRID+1:
		for i in GRID+1:
			var x=i*STEP-EDGE
			var z=j*STEP-EDGE
			var sx=x
			var sz=z
			for lane in NORTH:
				if absf(x-lane)<=6: sx=lane
			for lane in LANES:
				if absf(z-lane)<=6: sz=lane
			var h=elevation(sx,sz)
			if z in LANES or z-6 in LANES or z+6 in LANES:
				var crossing=roundf(river(sz)/6)*6
				if absf(x-crossing)<=30: h=3.4 if absf(x-crossing)==30 else 1.02
			heights.append(h)
			var col=color_at(x,z,h)
			var slope=(h-heights[-2] if i>0 else 0.0)+(h-heights[-GRID-2] if j>0 else 0.0)
			var shade=clampf(0.4-h*0.004+slope*0.052,0.02,0.65)
			var ink=col.darkened(shade) if h>=WATER else col
			if h>6 and fmod(h,10.0)<0.65: ink=ink.darkened(0.12)
			if road_gap(x,z)<3 and (h>=WATER or z in LANES): ink=Color("e0c997")
			image.set_pixel(i,j,ink)
			land_colors.append(col)
	overview=ImageTexture.create_from_image(image)
	for j in GRID:
		for i in GRID:
			var n=j*(GRID+1)+i
			var x=i*STEP-EDGE
			var z=j*STEP-EDGE
			var pts=[Vector3(x,heights[n],z),Vector3(x+STEP,heights[n+1],z),Vector3(x,heights[n+GRID+1],z+STEP),Vector3(x+STEP,heights[n+GRID+2],z+STEP)]
			for tri in [[0,1,2],[1,3,2]]:
				var a=pts[tri[0]]
				var b=pts[tri[1]]
				var c=pts[tri[2]]
				var normal=(c-a).cross(b-a).normalized()
				var col=land_colors[n].darkened(rand.randf_range(0.085,0.147))
				if normal.y<0.86: col=Color("938476")
				for p in [a,b,c]:
					vertices.append(p)
					normals.append(normal)
					colors.append(col)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	var ground=MeshInstance3D.new()
	ground.mesh=ArrayMesh.new()
	ground.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var m=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.roughness=1.0
	m.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	ground.material_override=m
	add_child(ground)
	ground.create_trimesh_collision()
	for side in [-1,1]:
		solid(Vector3(side*EDGE,30,0),Vector3(1,150,1201))
		solid(Vector3(0,30,side*EDGE),Vector3(1201,150,1))
	piece(Vector3(168,WATER-0.13,0),Vector3(150,0.26,1200),"258fa0")
	for j in 520:
		var z=rand.randf_range(-600,600)
		piece(Vector3(river(z)+rand.randf_range(-11,11),WATER, z),Vector3(rand.randf_range(0.8,4.4),0.035,0.29),"78c9c5")
	for lane in LANES: road(lane,false)
	for lane in NORTH: road(lane,true)

func road(lane,vertical):
	var bridge_x=roundf(river(lane)/6)*6
	for i in GRID:
		var u=i*STEP-EDGE
		if not vertical and absf(u+3-bridge_x)<30: continue
		for edge in [-1,1]:
			var a=at(lane,u) if vertical else at(u,lane)
			var b=at(lane,u+STEP) if vertical else at(u+STEP,lane)
			var slope=(b.y-a.y)/6
			var rot=Vector3(-atan(slope),0,0) if vertical else Vector3(0,0,atan(slope))
			var w=6.08*sqrt(1+slope*slope)
			var center=at(lane+edge*1.95,u+3) if vertical else at(u+3,lane+edge*1.95)
			center.y=(a.y+b.y)/2+0.037
			piece(center,Vector3(3.96,0.068,w) if vertical else Vector3(w,0.068,3.96),"71695e",0,rot)
			if edge==1:
				var mark=center+Vector3.UP*0.04
				if vertical: mark.x=lane
				else: mark.z=lane
				piece(mark,Vector3(0.12,0.015,2.5) if vertical else Vector3(2.5,0.015,0.12),"edd8ac",0,rot)
	if vertical: return
	var p=Vector3(bridge_x,3.4,lane)
	block(p+Vector3.DOWN*0.22,Vector3(60,0.46,9),"596064")
	for s in [-1,1]:
		for j in range(-28,30,4):
			var q=p+Vector3(j,0,s*4.34)
			block(q+Vector3.UP*0.48,Vector3(3.96,0.94,0.3),"a85433")
			piece(q+Vector3.UP*1.0,Vector3(4,0.1,0.38),"f1c277")
			if j%12==0: piece(q+Vector3.DOWN*1.8,Vector3(1,4,0.8),"41484c")
	for i in range(-28,29,6): piece(p+Vector3(i,0.02,0),Vector3(2.5,0.02,0.14),"ffde91")

func block(p,size,col,vault=false):
	piece(p,size,col)
	solid(p,size,vault)

func cabin(p,theme,wide):
	var wall=["e6d1a5","c88555","699998","d3bd91","98a5a2"][theme%5]
	var roof=["a84732","374954","a14a30","436268","8b4537"][theme%5]
	var w=7.0 if wide else 4.5
	var d=6.0 if wide else 4.0
	var h=4.8 if wide else 3.35
	builds.append(Vector2(p.x,p.z))
	piece(p,Vector3(2*w,0.05,2*d),"c6aa83")
	for s in [-1,1]:
		# Wide entrance at either end, and low window walls on each side.
		for e in [-1,1]:
			var window=p+Vector3(e*(w+1.22)*0.5,0,s*d)
			block(window+Vector3.UP*0.55,Vector3(w-1.22,1.1,0.26),wall,true)
			block(window+Vector3.UP*(h+2.26)*0.5,Vector3(w-1.22,h-2.26,0.26),wall)
			for edge in [-1,1]:
				var width=(w-2.84)*0.5
				block(window+Vector3(edge*(0.81+width*0.5),1.68,0),Vector3(width,1.16,0.26),wall)
				piece(window+Vector3(edge*1.05,1.68,0.16*s),Vector3(0.45,1.3,0.1),roof)
			piece(window+Vector3(0,1.1,0.1*s),Vector3(1.96,0.11,0.56),"655448")
			piece(window+Vector3(0,2.29,0.1*s),Vector3(1.96,0.1,0.38),"655448")
			block(p+Vector3(w*s,h/2,e*(d+1.3)*0.5),Vector3(0.24,h,d-1.3),wall)
			piece(p+Vector3(w*s,h/2,e*d),Vector3(0.39,h,0.39),"655448")
			piece(p+Vector3(e*1.23,1.24,s*d),Vector3(0.19,2.48,0.35),"54483c")
		block(p+Vector3(0,(h+2.5)*0.5,s*d),Vector3(2.46,h-2.5,0.27),wall)
		block(p+Vector3(w*s,0.49,0),Vector3(0.245,0.98,2.6),wall,true)
		block(p+Vector3(w*s,(h+2.4)*0.5,0),Vector3(0.25,h-2.4,2.6),wall)
		piece(p+Vector3(w*s,1,0),Vector3(0.42,0.09,2.8),roof)
		piece(p+Vector3(0,2.62,d*s),Vector3(3.15,0.23,0.88),roof)
		for e in [-1,1]:
			piece(p+Vector3(e*(w+1.28)*0.5,0.34,s*d),Vector3(w-1.26,0.64,0.3),"816858")
		var slope=0.27
		piece(p+Vector3(s*w*0.5,h+w*0.136,0),Vector3(w*1.15,0.25,2*d+1.1),roof,0,Vector3(0,0,-s*slope))
		for j in 5:
			piece(p+Vector3(0,h+(j+0.46)*w*0.053,s*d),Vector3(2*w*(1-j*0.2),w*0.054,0.22),wall)
	block(p+Vector3.UP*h,Vector3(w*2,0.17,d*2),roof)
	if not wide:
		piece(p+Vector3(w*0.58,h+0.82,-2),Vector3(0.7,2,0.7),"6c5545")
		piece(p+Vector3(w*0.58,h+1.82,-2),Vector3(0.88,0.14,0.88),"483c3a")
	crate(p+Vector3(w-1.35,0,-d+1.24))
	if wide:
		for j in 3:
			crate(p+Vector3(-w+1.25+j*1.42,0,d-1.4))
			if j!=1: crate(p+Vector3(-w+1.25+j*1.42,1.04,d-1.4))
	caches.append(p+Vector3(-1.85,0,-1.34))
	caches.append(p+Vector3(1.95,0,1.24))

func landmark(p,i):
	receivers.append(p+Vector3(0,2.25,3))
	piece(p+Vector3(0,1.12,3),Vector3(0.09,2.24,0.09),"354352")
	piece(p+Vector3(0,2.25,3),Vector3(0.38,0.25,0.38),"f7b745",6)
	if i%3==0:
		tower(p)
		blades.append(wheel)
		for j in range(-2,3):
			if j==0: continue
			var q=p+Vector3(j*4.4,0,6)
			block(q+Vector3.UP*0.53,Vector3(4.2,1.06,0.4),"886e57",true)
			piece(q+Vector3.UP*1.1,Vector3(4.32,0.09,0.54),"c9af7d")
	elif i%3==1:
		for dx in [-4,4]:
			var q=p+Vector3.RIGHT*dx
			piece(q+Vector3.UP*6,Vector3(6.8,12,6.8),"a6b1b2",12)
			solid(q+Vector3.UP*6,Vector3(5.9,12,5.9))
			piece(q+Vector3.UP*13,Vector3(7.3,2,7.3),"ac4d30",-12)
			for h in [2,9,11]: piece(q+Vector3.UP*h,Vector3(7.1,0.38,7.1),"647578",12)
	else:
		for j in 6:
			block(p+Vector3(0,j*4+2,0),Vector3(1,4,1),"e9e0cb" if j%2 else "b54d37")
		for h in [15,20,24]: piece(p+Vector3.UP*h,Vector3(3.8,0.28,3.8),"494555",8)
		piece(p+Vector3.UP*25,Vector3(0.82,1.4,0.82),"ff6538",8)

func village(i):
	var site=SITES[i]
	var p=Vector3(site[1],site[3],site[2])
	var flip=-1 if i%2 else 1
	var facing=-1 if i in [2,3,6,7,9] else 1
	var axis=Vector3(flip,1,facing)
	for j in 3:
		var q=p+axis*[Vector3(-15,0,21),Vector3(28,0,-9),Vector3(-30,0,-22)][j]
		spawns.append(q+Vector3.UP*0.06)
		spawn_angles.append(-0.36 if facing==1 else PI-0.36)
		caches.append(q+Vector3(0.44,0,-1.14)*facing)
		piece(q+Vector3(0,-0.013,-2.4*facing),Vector3(6.2,0.044,7.5),"c4ab70",9)
		for k in 18:
			var edge=q+Vector3((3.35+rand.randf()*1.5)*(-1 if k%2 else 1),0,rand.randf_range(-2.5,1.8)*facing)
			for n in 3:
				piece(edge+Vector3(n*0.1,0.11,0),Vector3(0.13,rand.randf_range(0.24,0.47),0.085),"799240",-3,Vector3(0,0,(1-n)*0.5))
		cabin(q+Vector3(0,0,-9*facing),i+j,(i+j)%3==1)
		for s in [-1,1]:
			var v=q+Vector3(5.5*s,0,2.7*facing)
			crate(v)
			if s==1: crate(v+Vector3.RIGHT*1.4)
	cabin(p+axis*Vector3(21,0,22),i+3,i%2==0)
	cabin(p+axis*Vector3(-15,0,-14),i+2,i%2!=0)
	landmark(p+axis*Vector3(11,0,-30),i)
	drops.append(p+axis*Vector3(10,0,8))
	for j in 12:
		var q=p+axis*Vector3(-31+(j%6)*4,0,32+floor(j/6.0)*5)
		if i==0:
			var cloth=["a33e31","32726b","d5883e"][j%3]
			piece(q+Vector3.UP*2.4,Vector3(3.6,0.25,3.1),cloth)
			block(q+Vector3.UP*0.49,Vector3(3.25,0.98,1.25),"8b5b3d",true)
			for side in [-1,1]:
				block(q+Vector3(1.48*side,1.6,0),Vector3(0.13,1.6,0.13),"54483c")
				piece(q+Vector3(0.83*side,2.48,0),Vector3(0.53,0.14,3.16),"ffdfaa")
		elif i%2==0:
			piece(q+Vector3.UP*0.93,Vector3(2.1,2.1,1.94),"e3af4c",9,Vector3(0,0,PI/2))
			solid(q+Vector3.UP*0.95,Vector3(1.9,1.9,1.9))
		elif j%3!=1:
			block(q+Vector3.UP*1.35,Vector3(3.68,2.7,4.5),"467382" if j%2 else "b14e33")
			for k in 5: piece(q+Vector3(-1.48+k*0.73,1.35,2.28),Vector3(0.12,2.5,0.1),"353e42")
	for offset in [Vector2(-32,11),Vector2(9,32),Vector2(-36,-8),Vector2(32,30),Vector2(10,-11),Vector2(-30,21)]:
		tree(p+axis*Vector3(offset.x,0,offset.y),1.14,i%2==0)

func tree(p,s,pine):
	piece(p+Vector3.UP*s*2,Vector3(0.54,4.7,0.54)*s,"694837",7)
	solid(p+Vector3.UP*1.9*s,Vector3(0.5,4.2,0.5)*s)
	if pine:
		for j in 3:
			piece(p+Vector3.UP*s*(3.2+j*1.5),Vector3(4.65-j,3.5,4.65-j)*s,["245e4c","31774e","518c4c"][j],-7,Vector3(0,s+j,0))
	else:
		for j in 3:
			piece(p+Vector3((j-1)*1.56,4.3+(1 if j==1 else 0),0.6*sin(j*4))*s,Vector3(4,3.4,4)*s,["638b39","88a83e","578748"][j],7,Vector3(0.2,s*2,0.24))

func landscape():
	for i in 4000:
		var p=at(rand.randf_range(-591,591),rand.randf_range(-591,591))
		if p.y<3.5 or road_gap(p.x,p.z)<8: continue
		var free=true
		for site in SITES:
			if Vector2(p.x-site[1],p.z-site[2]).length()<53:
				free=false
				break
		if not free: continue
		var s=rand.randf_range(0.71,1.78)
		if i%4==0:
			piece(p,Vector3(3.65,3.1,3.25)*s,"887e6d",6,Vector3(0.17,i,0.28))
			solid(p+Vector3.UP*s*0.28,Vector3(2.9,2.45,2.7)*s)
		elif i%5==0:
			piece(p+Vector3.UP*0.43*s,Vector3(2,1.32,2)*s,"698637",7)
		elif p.x>0 or p.z< -60 or i%2==1: tree(p,s,p.x>0 or p.z< -60)
	for j in 44:
		var v=Vector3(sin(j*2.4),0,cos(j*2.4))
		v*=687.0/maxf(absf(v.x),absf(v.z))
		var h=rand.randf_range(95,255)
		piece(v+Vector3.DOWN*22,Vector3(242,h,225),"636b67",-7,Vector3(0.06,j,0.07))
		piece(v+Vector3.UP*(h*0.32-22),Vector3(106,h*0.46,106),"78817c",-6,Vector3(-0.14,j,0.08))
		var cloud=Vector3(rand.randf_range(-580,580),rand.randf_range(94,127),rand.randf_range(-580,580))
		for k in 4:
			piece(cloud+Vector3(k*13,rand.randf_range(-4,4),0),Vector3(44,rand.randf_range(6,14),25),"fff5e2",8)

# Keep only the nine closest cells active even with the compatibility renderer.
func update_grass(at):
	var center=Vector2i(floori((at.x+EDGE)/60.0),floori((at.z+EDGE)/60.0))
	if grass_center==center: return
	grass_center=center
	for cell in grass_cells:
		var d=(cell-center).abs()
		grass_cells[cell].visible=d.x<=1 and d.y<=1

func grassland():
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var angle=i*2.4
		var side=Vector3(cos(angle),0,sin(angle))
		var base=side*(0.08+0.024*i)
		var width=side.cross(Vector3.UP)*0.079
		var tip=base+side*0.17+Vector3.UP*(0.55-0.025*i)
		for point in [base-width,base+width,tip]:
			surface.set_color(Color("a7bd4b") if point==tip else Color("54712d"))
			surface.set_normal(Vector3.UP)
			surface.add_vertex(point)
	var mesh=surface.commit()
	var m=StandardMaterial3D.new()
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	mesh.surface_set_material(0,m)
	for row in 20:
		for col in 20:
			var transforms=[]
			var origin=Vector3(col*60-EDGE+30,0,row*60-EDGE+30)
			for i in 100:
				var x=col*60-EDGE+rand.randf_range(0,60)
				var z=row*60-EDGE+rand.randf_range(0,60)
				if road_gap(x,z)<5.6 or floor_at(x,z)<2.1: continue
				var open=true
				for house in builds:
					if absf(house.x-x)<9 and absf(house.y-z)<8:
						open=false
						break
				if not open: continue
				var size=rand.randf_range(0.65,1.37)
				for j in 4:
					var p=at(x+rand.randf_range(-1,1),z+rand.randf_range(-1,1))
					var scale_factor=size*rand.randf_range(0.7,1.23)
					transforms.append(Transform3D(Basis(Vector3.UP,rand.randf()*TAU).scaled(Vector3.ONE*scale_factor),p-origin-Vector3.UP*0.05))
			if transforms.is_empty(): continue
			var group=MultiMeshInstance3D.new()
			var mm=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.mesh=mesh
			mm.instance_count=transforms.size()
			for i in transforms.size(): mm.set_instance_transform(i,transforms[i])
			group.multimesh=mm
			group.position=origin
			group.visible=false
			grass_cells[Vector2i(col,row)]=group
			group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(group)

func _ready():
	lighting()
	var env=get_node("Sky").environment
	env.fog_density=0.00145
	env.ambient_light_energy=0.43
	env.fog_light_energy=0.78
	env.tonemap_exposure=0.88
	env.sky.sky_material.ground_bottom_color=Color("b6d6e1")
	env.sky.sky_material.ground_horizon_color=Color("e8f5ef")
	env.fog_light_color=Color("8eb7ca")
	env.sky.sky_material.sky_horizon_color=Color("e8f5ef")
	rand.seed=735
	terrain()
	for i in SITES.size(): village(i)
	landscape()
	grassland()
	bake()

func _process(delta):
	for blade in blades: blade.rotate_z(delta*0.38)
	var camera=get_viewport().get_camera_3d()
	if camera: update_grass(camera.global_position)
