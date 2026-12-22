extends RefCounted

# First entry in each group is the default. Firearm profiles are defined in weapons.gd.
const MELEE=["melee","crowbar","axe"]
const HELD=["gun0","gun1","gun2","ammo3","ammo4","melee"]
const VARIANTS={
	"gun0":["Assault_Rifle_West","Rifle_Assault_East","Rifle_West","Rifle_Battle_East",
		"Assault_Rifle","Assault_Rifle-Bgvuu4CUMV","Bullpup",
		"Smg_West","Smg_Full_East","Smg_Compact_East","Smg_Compact_West",
		"Submachine_Gun-nsP3JukU73","Sniper_Rifle_East","Sniper_Rifle_West",
		"Sniper_Material_West",
		"Sniper_Rifle-i65hEldsw6","Sniper_Rifle-TKaBjAEofL"],
	"gun1":["Shotgun_Auto_West","Shotgun-ZmPTnh7njL","Shotgun_Short_Stock"],
	"gun2":["Revolver-9C26wSpMS0","Pistol_West","Pistol_Compact_East","Pistol-52kQzphmeF","Flare_Gun"],
	"ammo3":["Frag_Grenade_West","Incendiary_Grenade_East","Flashbang_Grenade_East"],
	"ammo4":["Smoke_Grenade_West"],
	"melee":["Frying_Pan","Crowbar","Hand_Axe"],
	"dot":["Red_Dot","Holographic"],"2x":["Magnified_Sight","Magnified"],
	"4x":["Scope","Scope_Quaternius"],"6x":["Rifle_Scope"],
	"brake":["brake"],"choke":["choke"],"silencer":["Suppressor","Suppressor-QWfBIqy0VW"],
	"grip":["Foregrip","Foregrip-yGxkn9quFx","Bipod","Tripod"],
	"laser":["Flashlight_Attachment","Flashlight_Attachment-O04ECvCIwJ"],
	"large":["large"],"fast":["fast"],"stock":["stock"],
	"helm":["helm"],"heavy":["heavy"],"vest":["vest"],"plate":["plate"],"titan":["titan"],
	"pack1":["pack1"],"pack2":["pack2"],"pack3":["pack3"],
	"aid":["First_Aid_Kit","First_Aid_Kit-wP00rePSRD","Health"]
}
var choices={}

# The file suffixes stay stable when the selector omits a near-duplicate.
const SUFFIX={"gun0":[0,1,2,3,4,6,7,8,9,10,11,13,14,15,17,20,21],"gun1":[0,1,2],"gun2":[0,1,2,4,5]}

static func key(id,index):
	if id=="melee": return MELEE[index]
	if id in SUFFIX: index=SUFFIX[id][index]
	return id if index==0 else "%s_%02d" % [id,index]

func current(id):
	return key(id,choices.get(id,0))

func title(id,index):
	if id=="melee": return ["Chảo","Xà beng","Rìu"][index]
	var model=VARIANTS[id][index]
	return model.get_slice("-",0).replace("_"," ")

static func spawn(root,asset,at=Vector3.ZERO):
	var part=MeshInstance3D.new()
	part.mesh=load("res://field_models/"+asset+".res")
	part.name=asset
	root.add_child(part)
	part.position=at
	return part

func place(root,id,at=Vector3.ZERO):
	return spawn(root,current(id),at)

func assemble(root,family,kit,asset=""):
	var id=HELD[family]
	if asset=="": asset=current(id)
	var weapon=spawn(root,asset)
	if family>=3: return Vector3.ZERO
	var bounds=weapon.get_aabb()
	var length=bounds.end.z
	var primary=asset==id and family<2
	var barrel_y=0.066
	var rail_y=weapon.mesh.get_meta("rail")
	var rail_z=clampf(length*0.53,0.13,0.32)
	if primary:
		if not kit.has("mag"): spawn(root,id+"_mag")
		if family==0 and not kit.has("stock"): spawn(root,"gun0_stock")
	if kit.has("optic"):
		var optic=place(root,kit.optic)
		var base=optic.get_aabb()
		optic.position=Vector3(0,rail_y-base.position.y-0.003,0.074)
	if kit.has("rail"):
		var rail=place(root,kit.rail)
		var b=rail.get_aabb()
		if kit.rail=="grip":
			rail.position=Vector3(0,0.031-b.end.y,rail_z)
		else:
			rail.position=Vector3(0,0.048-b.end.y,rail_z)
	# The revolver takes a speed loader, which isn't left on the weapon.
	if kit.has("mag") and family!=2:
		var mag=place(root,kit.mag)
		if primary:
			mag.position=Vector3(0,0.043,0.144 if family==0 else 0.196)
			mag.scale=Vector3(1.25,1.10,1.33)
		else:
			mag.position=Vector3(0,0.047,0.123)
	if kit.has("stock"):
		var stock=place(root,"stock")
		stock.position=Vector3(0,0.066,bounds.position.z+0.018)
		if primary and family==0: stock.scale=Vector3(1,1,1.27)
		else: stock.scale=Vector3(1,1,0.43)
	if kit.has("tip"):
		var tip=place(root,kit.tip)
		var b=tip.get_aabb()
		tip.position=Vector3(0,barrel_y,length-b.position.z-0.006)
		length=tip.position.z+b.end.z
	return Vector3(0,barrel_y,length)
