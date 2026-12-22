extends SceneTree
# godot --headless --script tools/bake_field_models.gd
# Build static meshes from the selected GLBs. No source assets are overwritten.
const Kit=preload("res://field_kit.gd")
const SOURCE="res://asset_library/"
const OUT="res://field_models/"
# Length in metres, grip fraction from rear, barrel height fraction from bottom.
const PROFILES={
	"gun0":[[0.80,0.339,0.76],[0.84,0.33,0.75],[0.93,0.30,0.65],[0.86,0.31,0.77],
		[0.86,0.31,0.82],[0.86,0.31,0.82],[0.86,0.305,0.76],[0.74,0.46,0.80],
		[0.70,0.405,0.80],[0.70,0.39,0.78],[0.655,0.41,0.83],[0.62,0.535,0.84],
		[0.65,0.41,0.77],[0.65,0.46,0.80],[1.02,0.32,0.72],[1.06,0.28,0.64],
		[1.09,0.26,0.69],[1.18,0.24,0.66],[1.07,0.25,0.68],[1.18,0.26,0.71],
		[1.09,0.27,0.77],[1.12,0.28,0.65]],
	"gun1":[[0.91,0.286,0.68],[1.03,0.285,0.83],[0.77,0.112,0.74]],
	"gun2":[[0.36,0.146,0.76],[0.236,0.17,0.85],[0.227,0.19,0.85],[0.248,0.19,0.85],[0.275,0.16,0.85],[0.28,0.22,0.75]]
}
const SIZES={"ammo3":0.16,"ammo4":0.18,"aid":0.305,"4x":0.285,"6x":0.345,
	"dot":0.093,"2x":0.155,"grip":0.133,"silencer":0.19,"laser":0.109}
var saved=0

func _init():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var models=JSON.parse_string(FileAccess.get_file_as_string(SOURCE+"red_mesa_selection.json")).models
	var files={}
	var selected=0
	var melee_only="--melee" in OS.get_cmdline_user_args()
	for entry in models:
		var name=entry.file.get_file().get_basename()
		if name=="Scope" and "Quaternius" in entry.file: name+="_Quaternius"
		files[name]=entry
	for id in Kit.VARIANTS:
		for i in Kit.VARIANTS[id].size():
			if melee_only and (id!="melee" or i==0): continue
			var name=Kit.VARIANTS[id][i]
			var entry=files[name]
			if entry.slot!=null:
				assert(entry.slot=={"gun0":"carbine"}.get(id,id) and i==0)
			bake(id,i,entry.file)
			selected+=1
	print("Baked ",saved," meshes for ",selected," picks")
	quit(0 if saved==selected+(0 if melee_only else 3) else 1)

func fitting(id,i,path,b):
	if "/Red_Mesa/" in path:
		if id in ["pack1","pack2","pack3"]:
			return Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
		return Transform3D.IDENTITY
	# Source meshes are Z up. The rig points its barrel along local +Z.
	var x_forward="/Quaternius" in path and (id in PROFILES or id=="4x" or "Bipod" in path)
	var axes=Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP) if x_forward else Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP)
	if id=="aid": axes=Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
	var box=Transform3D(axes,Vector3.ZERO)*b
	var factor=1.0
	var pivot=box.get_center()
	var offset=Vector3.ZERO
	if id in PROFILES:
		var p=PROFILES[id][Kit.SUFFIX[id][i]]
		factor=p[0]/box.size.z
		pivot.z=box.position.z+box.size.z*p[1]
		pivot.y=box.position.y+box.size.y*p[2]
		pivot.x=0
		offset.y=0.066
	elif id=="melee":
		factor=[0.47,0.67,0.57][i]/box.size.y
		pivot.y=box.position.y+0.115/factor
	else:
		var span=SIZES[id]
		if id=="grip" and i>=2: span=0.205
		if id=="ammo3" and i==1: span=0.245
		factor=span/box.size[box.size.max_axis_index()]
	return Transform3D(axes.scaled(Vector3.ONE*factor),offset-pivot*factor)

func save_mesh(mesh,key):
	var err=ResourceSaver.save(mesh,OUT+key+".res",ResourceSaver.FLAG_COMPRESS)
	if err==OK: saved+=1
	else: push_error("Save failed "+key)

func bake(id,i,path):
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	state.handle_binary_image=GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if doc.append_from_file(SOURCE+path,state)!=OK:
		push_error(path)
		return
	var source=state.get_meshes()[0].mesh.get_mesh()
	var fit=fitting(id,i,path,source.get_aabb())
	var rotation=fit.basis.orthonormalized()
	var key=Kit.key(id,i)
	var parts={"":ArrayMesh.new()}
	var split={}
	if key=="gun0": split={1:"_mag",8:"_stock"}
	if key=="gun1": split={2:"_mag"}
	for suffix in split.values(): parts[suffix]=ArrayMesh.new()
	for s in source.get_surface_count():
		var a=source.surface_get_arrays(s)
		var mat=source.surface_get_material(s)
		# Lift near-black metal slightly for the shaded side of the weapon.
		if mat and "Pichuliru" in path and mat.albedo_color.v<0.22:
			mat.albedo_color=Color("29323b") if mat.albedo_color.v<0.12 else Color("424950")
		var verts=a[Mesh.ARRAY_VERTEX]
		var normals=a[Mesh.ARRAY_NORMAL]
		var bones=a[Mesh.ARRAY_BONES]
		var indices=a[Mesh.ARRAY_INDEX]
		if indices==null:
			indices=PackedInt32Array(range(verts.size()))
		var groups={}
		for t in range(0,indices.size(),3):
			var suffix="" if split.is_empty() else split.get(bones[indices[t]*4],"")
			if not groups.has(suffix): groups[suffix]=[]
			for k in 3: groups[suffix].append(indices[t+k])
		for suffix in groups:
			var remap={}
			var out=[]
			out.resize(Mesh.ARRAY_MAX)
			var v=PackedVector3Array()
			var n=PackedVector3Array()
			var uv=PackedVector2Array()
			var triangles=PackedInt32Array()
			for idx in groups[suffix]:
				if not remap.has(idx):
					remap[idx]=v.size()
					v.append(fit*verts[idx])
					n.append((rotation*normals[idx]).normalized())
					if a[Mesh.ARRAY_TEX_UV]!=null: uv.append(a[Mesh.ARRAY_TEX_UV][idx])
				triangles.append(remap[idx])
			out[Mesh.ARRAY_VERTEX]=v
			out[Mesh.ARRAY_NORMAL]=n
			out[Mesh.ARRAY_INDEX]=triangles
			if not uv.is_empty(): out[Mesh.ARRAY_TEX_UV]=uv
			var mesh=parts[suffix]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
			mesh.surface_set_material(mesh.get_surface_count()-1,mat)
	if id in PROFILES:
		var rail={"gun0":0.104,"gun1":0.122,"gun2":0.097}.get(key,minf(0.137,parts[""].get_aabb().end.y))
		parts[""].set_meta("rail",rail)
	for suffix in parts:
		save_mesh(parts[suffix],key+suffix)
