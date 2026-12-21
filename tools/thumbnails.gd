extends SceneTree
# Run with the desktop renderer and --script tools/thumbnails.gd, then import.
const Gear=preload("res://equipment.gd")
const AXIS=Vector3(PI/2,0,0)
var stage=SubViewport.new()
var cam=Camera3D.new()
var w=preload("res://desert.gd").new()
var rig=preload("res://guard.gd").new()
var holder: Node3D

func _initialize():
	bake.call_deferred()

func bake():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://thumbs"))
	stage.own_world_3d=true
	stage.transparent_bg=true
	stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	stage.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("ebf3ff")
	cam.environment.ambient_light_energy=0.85
	for data in [[Vector3(-48,32,0),1.3],[Vector3(-31,-145,0),1.1]]:
		var light=DirectionalLight3D.new()
		stage.add_child(light)
		light.rotation_degrees=data[0]
		light.light_energy=data[1]
	# The preview needs only the weapon assembly, without a live player.
	var kit=Gear.new()
	rig.setup(w,rig,kit)
	for id in Gear.ITEMS.keys()+["ammo0","ammo1","ammo2","ammo3","ammo4","gun0","gun1","gun2"]:
		if id=="rounds": continue
		holder=Node3D.new()
		stage.add_child(holder)
		stage.size=Vector2i(216,176)
		var view=Vector3(0.6,0.42,1)
		if id.begins_with("gun"):
			var index=int(id.right(1))
			weapon(index)
			view=Vector3(1,0.145,0.08)
			stage.size=Vector2i([720,820,420][index],260)
		elif id.begins_with("ammo"):
			var index=int(id.right(1))
			if index<3: ammo(index)
			else: weapon(index)
		else:
			match Gear.ITEMS[id][1]:
				"pack":
					view.z=-1
					Gear.pack_mesh(w,holder,id)
				"head": Gear.helmet(w,holder,Vector3.ZERO,id=="heavy")
				"body":
					Gear.vest(w,holder,id!="vest")
					if id=="titan": part(0,0.131,0.17,0.21,0.048,0.028,"ffad41")
				"supply":
					part(0,0,0,32,22,14,"b32c26")
					part(0,12,0,27,3,13,"512526")
					part(0,15,0,12,3,5,"28333c")
					part(0,0,7,16,5,1,"fff2d2")
					part(0,0,7,5,16,1,"fff2d2")
					holder.scale=Vector3.ONE*0.01
				_:
					attachment(id)
					view=Vector3(1,0.44,0.76) if id!="dot" else Vector3(0.56,0.4,-1)
		cam.position=view.normalized()*4
		cam.look_at(Vector3.ZERO)
		var bounds=AABB()
		for m in holder.get_children():
			var b=cam.global_transform.affine_inverse()*m.global_transform*m.get_aabb()
			bounds=b if not bounds.has_volume() else bounds.merge(b)
		cam.size=maxf(bounds.size.y,bounds.size.x*stage.size.y/stage.size.x)*1.065
		cam.position+=cam.basis*Vector3(bounds.get_center().x,bounds.get_center().y,0)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var err=stage.get_texture().get_image().save_png("res://thumbs/"+id+".png")
		if err!=OK: push_error(id)
		holder.free()
	rig.free()
	kit.drop.chute.free()
	kit.drop.case_mesh.free()
	kit.drop.free()
	kit.rack_items.free()
	kit.free()
	w.free()
	quit()

func part(x,y,z,a,b,c,tint,n=0,angle=Vector3.ZERO):
	w.part(holder,Vector3(x,y,z),Vector3(a,b,c),tint,n,angle)

func weapon(i):
	rig.equip(i)
	for m in rig.gun.get_children():
		if m is MeshInstance3D: holder.add_child(m.duplicate())
	if i>=3:
		part(0,0.12,0,0.032,0.02,0.115,"66767c")
		part(0,0.06,0.064,0.032,0.13,0.017,"36414a")
		return
	var steel="596970"
	part(0,-0.055,0.084,0.027,0.012,0.109,steel)
	part(0,-0.025,0.11,0.027,0.071,0.012,steel)
	part(0,-0.016,0.071,0.019,0.05,0.012,"171e23",0,Vector3(0.4,0,0))
	part(0,0.112,-0.046,0.069,0.03,0.034,"182126")
	part(0.048,0.074,0.18,0.012,0.026,0.098,steel)
	for z in [-0.038,0.035,0.115,0.211]:
		part(0.048,0.027,z,0.012,0.006,0.012,"bdb9a0",8,Vector3(0,0,PI/2))
	for j in 5:
		part(0.038,-0.048-j*0.019,0.002+j*0.0048,0.006,0.009,0.07,"723921",0,Vector3(-0.25,0,0))
	if i==2:
		part(0,0.055,0.28,0.072,0.085,0.104,steel)
		return
	part(0.039,0.031,-0.142,0.012,0.033,0.112,"db853e")
	part(0,0.066,0.66 if i==0 else 0.746,0.072,0.059,0.072,steel,10,AXIS)
	if i==0:
		for j in 11: part(0,0.107,0.04+j*0.022,0.083,0.012,0.014,steel)
		for j in 4:
			part(0.04,-0.081,0.11+j*0.02,0.005,0.17,0.009,"34444b",0,Vector3(-0.18,0,0))
	else:
		for j in 5: part(0.052,0.05,-0.018+j*0.031,0.032,0.077,0.024,"bc382b",8)

func attachment(id):
	var field=Gear.ITEMS[id][1]
	Gear.accessory(w,holder,{field:id},0.68)
	match field:
		"optic":
			if id=="dot":
				part(0,0.146,0.019,0.009,0.009,0.005,"ff3311")
				part(0,0.101,0.046,0.093,0.026,0.072,"354347")
			else:
				part(0,0.202,0.056,0.058,0.055,0.058,"465358",10)
				part(0,0.081,0.056,0.09,0.05,0.112,"354347")
				for z in [0.011,0.101]: part(0,0.146,z,0.109,0.015,0.109,"615d47",10,AXIS)
		"tip":
			var end={"silencer":0.886,"brake":0.777,"choke":0.754}[id]
			part(0,0.066,end,0.046,0.004,0.046,"0f161a",8,AXIS)
			part(0,0.066,0.694,0.08,0.022,0.08,"738182",8,AXIS)
		"mag":
			part(0,-0.146,0.167,0.073,0.15,0.094,"26353c")
			for z in [0.142,0.169,0.196]: part(0.038,-0.141,z,0.009,0.115,0.01,"536166")
			part(0,-0.071,0.167,0.042,0.11,0.042,"dda64c",8,AXIS)
		"rail":
			if id=="grip":
				part(0,0,0.318,0.091,0.034,0.099,"435559")
				for j in 4: part(0,-0.065-j*0.024,0.318,0.08,0.01,0.08,"415156",7)
			else: part(-0.059,0.058,0.228,0.04,0.021,0.087,"536166")
		"stock":
			part(0,0.021,-0.156,0.074,0.069,0.146,"556054")
			part(0,-0.04,-0.171,0.066,0.025,0.129,"2a383c",0,Vector3(-0.52,0,0))

func ammo(i):
	var color=["477043","b94024","416c97"][i]
	part(0,0,0,23,14,12,color)
	part(0,6,0,24,3,13,"323f3b")
	part(0,0,6,13,5,1,"f7d592")
	for j in 3:
		var x=4+j*4
		var h=[15,12,9][i]
		part(x,-6,9,3.8,2,3.8,"da8e37",8)
		part(x,-5+h*0.5,9,3.4,h,3.4,"e5b653" if i!=1 else "c7281b",8)
		if i!=1: part(x,h-3,9,3.15,5,3.15,"b5662d",-8)
	holder.scale=Vector3.ONE*0.01
