extends SceneTree
# Run with the desktop renderer and --script tools/thumbnails.gd, then import.
const Kit=preload("res://field_kit.gd")
var stage=SubViewport.new()
var cam=Camera3D.new()
var w=preload("res://desert.gd").new()
var kit=Kit.new()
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
	var work=[]
	for id in Kit.VARIANTS:
		for i in Kit.VARIANTS[id].size():
			if "--melee" in OS.get_cmdline_user_args() and (id!="melee" or i==0): continue
			work.append([id,i])
	for pair in work:
		var id=pair[0]
		var i=pair[1]
		kit.choices[id]=i
		holder=Node3D.new()
		stage.add_child(holder)
		stage.size=Vector2i(216,176)
		var view=Vector3(0.6,0.42,1)
		if id.begins_with("gun"):
			kit.assemble(holder,Kit.HELD.find(id),{})
			view=Vector3(1,0.145,0.08)
			stage.size=Vector2i(720,260)
		else:
			kit.place(holder,id)
			if id.begins_with("pack"): view.z=-1
			if id in ["grip","laser","stock","large","fast","silencer","choke","brake","dot","2x","4x","6x"]:
				view=Vector3(1,0.44,-0.76)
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
		var err=stage.get_texture().get_image().save_png("res://thumbs/"+kit.current(id)+".png")
		if err!=OK: push_error(id)
		holder.free()
	w.free()
	quit()
