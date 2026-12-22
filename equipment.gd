extends Node3D

# Compatibility bits 1/2/4 refer to rifle, shotgun and pistol families.
const ITEMS={
	"pack1":["Ba lô cấp 1","pack",0,"72 điểm sức chứa"],
	"pack2":["Ba lô cấp 2","pack",0,"96 điểm sức chứa"],
	"pack3":["Ba lô cấp 3","pack",0,"128 điểm sức chứa"],
	"titan":["Giáp đặc nhiệm","body",0,"Chặn 60% sát thương thân",210],
	"6x":["Ống ngắm 6×","optic",1,"Phóng đại 6×"],
	"aid":["Túi y tế ×2","supply",0,"Thêm hai lượt hồi máu"],
	"rounds":["Đạn 5,56 mm ×60","supply",0,"Thêm 60 viên dự trữ"],
	"helm":["Mũ tuần tra","head",0,"Chặn 32% sát thương đầu",75],
	"heavy":["Mũ chiến thuật","head",0,"Chặn 52% sát thương đầu",115],
	"vest":["Giáp nhẹ","body",0,"Chặn 28% sát thương thân",105],
	"plate":["Giáp tấm","body",0,"Chặn 46% sát thương thân",155],
	"dot":["Chấm đỏ","optic",7,"Tâm đỏ · ngắm nhanh"],
	"2x":["Ống ngắm 2×","optic",7,"Phóng đại 2×"],
	"4x":["Ống ngắm 4×","optic",1,"Phóng đại 4×"],
	"brake":["Bù giật","tip",5,"Giảm 28% độ giật"],
	"silencer":["Giảm thanh","tip",1,"Giảm âm và chớp lửa"],
	"choke":["Choke","tip",2,"Thu hẹp 45% chùm đạn"],
	"grip":["Tay cầm dọc","rail",1,"Giảm 22% giật dọc"],
	"laser":["Laser","rail",7,"Giảm 40% tản đạn bắn hông"],
	"large":["Băng mở rộng","mag",3,"Thêm 10 viên / 2 viên"],
	"fast":["Nạp nhanh","mag",7,"Thay đạn nhanh hơn 30%"],
	"stock":["Báng ổn định","stock",3,"Giảm giật ngang, hồi nhanh"]
}
const LABELS={"pack":"BA LÔ","supply":"TIẾP TẾ","head":"MŨ","body":"GIÁP","optic":"ỐNG NGẮM","tip":"ĐẦU NÒNG","rail":"RAY DƯỚI","mag":"NẠP ĐẠN","stock":"BÁNG"}
const PROTECT={"titan":0.60,"helm":0.32,"heavy":0.52,"vest":0.28,"plate":0.46}
const RACK=Vector3(1.92,0,2.93)
var g
var models=preload("res://field_kit.gd").new()
var bag={}
var armor={}
var mounts=[{},{},{}]
var life={}
var open=false
var selected=0
var message=""
const PACKS={"pack1":72,"pack2":96,"pack3":128}
const WEIGHT={"pack":5,"body":12,"head":7,"mag":3,"optic":4,"tip":3,"stock":4,"rail":3,"supply":5}
const EXCLUSIVE=["pack3","titan","heavy","6x","silencer","aid","rounds"]
const RARE=["pack3","6x","titan","aid","rounds"]
var drop=preload("res://airdrop.gd").new()
var rack=[]
var ground={}
const RESERVES=["ammo0","ammo1","ammo2","ammo3","ammo4","ammo5","ammo6","kits","drink"]
const RESERVE_NAMES=["Đạn 5,56 mm","Đạn 12 gauge","Đạn 9 mm","Lựu đạn","Lựu đạn khói","Đạn 7,62 mm","Đạn pháo sáng","Túi y tế","Nước tăng lực"]
var stacks={}
var rack_items=Node3D.new()

# Ground instances keep separate quantities and durability. In the bag, slots
# refer to catalog keys so the existing compatibility rules still apply.
var finds={}
# Each occupied hotkey stores its own baked asset key, including the variant.
var guns=["gun0","gun1","gun2"]
var fire_modes=[0,0,0]
var serial=0
var loot_source=""
const SURVIVAL_SLOTS={"pack1":8,"pack2":12,"pack3":16}

func equipped(slot):
	return slot>=0 and slot<3 and guns[slot]!=""

func family(slot):
	return g.Weapons.family(guns[slot]) if equipped(slot) else slot

func is_melee(id):
	return id in finds and finds[id].item in models.MELEE

func is_weapon(id):
	return id in finds and finds[id].has("ammo")

func accepts(key,slot):
	return slot in [0,1,2] and (slot==2)==(g.Weapons.family(key)==g.Weapons.PISTOL)

func pickup_slot(id):
	if not accepts(kind(id),0): return 2
	for slot in 2:
		if not equipped(slot): return slot
	if open and selected<2: return selected
	if g.slot<2: return g.slot
	return g.last_gun if g.last_gun<2 else 0

func swap_primaries(source,dest):
	if source not in [0,1] or dest not in [0,1]:
		return reject("Ô 3 chỉ dành cho súng lục.")
	if source==dest or not equipped(source): return false
	var moving=not equipped(dest)
	for values in [guns,mounts,fire_modes,g.ammo]:
		var temp=values[0]
		values[0]=values[1]
		values[1]=temp
	if selected<2: selected=1-selected
	if g.last_gun<2: g.last_gun=1-g.last_gun
	if g.slot<2:
		g.slot=1-g.slot
		g.rig.equip(g.slot)
	message="Đã chuyển súng sang ô %d." % (dest+1) if moving else "Đã đổi chỗ hai súng chính."
	g.combat.sound("click")
	return true

var scattering=false
var authorized=""
var pending_claims={}
var crates={}
var crate_items={}

func death_items():
	var rows=[]
	for i in 3:
		if equipped(i): rows.append([guns[i],g.ammo[i],fire_modes[i],mounts[i].values()])
	for item in bag:
		if owner(item) in [0,1,2]: continue
		rows.append([item,life.get(item,-1)])
	for item in RESERVES:
		var amount=stock_count(item)
		if amount>0: rows.append([item,amount])
	rows.append([models.current("melee"),-1])
	return rows

func add_crate(packet):
	if packet.id in crates: return
	var root=Node3D.new()
	add_child(root)
	root.position=g.net.vec(packet.pos)
	var hit=g.combat.ray(root.position+Vector3.UP*0.25,root.position+Vector3.DOWN*100,1)
	if not hit.is_empty(): root.position=hit.position
	var w=g.world
	w.part(root,Vector3(0,0.21,0),Vector3(0.98,0.4,0.64),"34404a")
	w.part(root,Vector3(0,0.44,0),Vector3(1.02,0.11,0.67),"657066")
	for s in [-1,1]:
		w.part(root,Vector3(s*0.35,0.26,0),Vector3(0.091,0.51,0.69),"191f29")
		w.part(root,Vector3(0,0.31,s*0.33),Vector3(0.23,0.09,0.04),"f0a33d")
		w.part(root,Vector3(0,0.507,0),Vector3(0.28,0.021,0.055),"ffba4e",0,Vector3(0,s*0.78,0))
	var box={"node":root,"tag":packet.name,"stock":[]}
	crates[packet.id]=box
	for data in packet.items:
		var id=data.key
		crate_items[id]=packet.id
		box.stock.append(id)
		if data.has("count"):
			stacks[id]={"item":data.item,"count":int(data.count)}
		elif data.has("ammo"):
			finds[id]={"item":data.item,"ammo":int(data.ammo),"mode":int(data.mode),"mounts":data.mounts}
		else: finds[id]={"item":data.item,"hp":int(data.hp)}

func near_box(box):
	var pos=box.node.position
	return g.body.position.distance_to(pos)<2.55 and g.combat.ray(g.body.position+Vector3.UP*g.eye_height(),pos+Vector3.UP*0.45,1).is_empty()

func crate_name(id):
	return crates[crate_items[id]].tag if id in crate_items else ""


func stash(item,p,amount=0,hp=-1,id=""):
	if id=="":
		if g.online and not scattering:
			g.net.send({"op":"drop","item":item,"pos":g.net.xyz(p),"amount":amount,"hp":hp})
			return ""
		serial+=1
		id="loot_%d" % serial
	if item in g.Weapons.PROFILE:
		finds[id]={"item":item,"ammo":amount}
	elif item in models.MELEE:
		finds[id]={"item":item}
	elif item in RESERVES:
		stacks[id]={"item":item,"count":amount}
	else:
		finds[id]={"item":item,"hp":ITEMS[item][4] if hp<0 and item in PROTECT else hp}
	place(id,p)
	return id

func scatter():
	var rng=RandomNumberGenerator.new()
	if g.online: rng.seed=g.match_seed
	elif g.testing: rng.seed=912+g.round_id
	else: rng.randomize()
	var wear=["pack1","helm","vest","pack2","plate"]
	var mods=["dot","grip","2x","4x","laser","brake","large","choke","stock","fast"]
	var supplies=["kits","ammo3","ammo4"]
	var decks=[[],[],[]]
	var cache_index=0
	for pos in g.world.caches:
		for group in [wear,mods,supplies]:
			if cache_index>0 and cache_index%group.size()==0:
				for j in range(group.size()-1,0,-1):
					var other=rng.randi_range(0,j)
					var tmp=group[other]
					group[other]=group[j]
					group[j]=tmp
		var index=cache_index%13
		var slot=[0,2,1,1,0,2,2,1,0,2,0,1,0][index]
		var variants=models.VARIANTS[models.HELD[slot]].size()
		if decks[slot].is_empty():
			for variant in variants:
				if models.key(models.HELD[slot],variant) not in g.Weapons.AIRDROP:
					decks[slot].append(variant)
		var pick=0 if cache_index==0 else rng.randi_range(0,decks[slot].size()-1)
		var v=decks[slot].pop_at(pick)
		var key=models.key(models.HELD[slot],v)
		var online_deck=g.online and not g.net.plan.is_empty()
		if online_deck: key=g.net.plan[cache_index*5]
		var p=g.Weapons.get_stats(key)
		stash(key,pos,p.capacity)
		stash(RESERVES[p.pool],pos+Vector3(0.77,0,0.45),p.capacity*2)
		stash(g.net.plan[cache_index*5+2] if online_deck else wear[cache_index%wear.size()],pos+Vector3(-0.77,0,0.43))
		stash(g.net.plan[cache_index*5+3] if online_deck else mods[cache_index%mods.size()],pos+Vector3(0.76,0,-0.46))
		stash(g.net.plan[cache_index*5+4] if online_deck else supplies[cache_index%3],pos+Vector3(-0.76,0,-0.46),1)
		cache_index+=1
	for i in g.world.spawns.size():
		var p=g.world.spawns[i]-Vector3.UP*0.06
		stash("drink",p+Vector3.LEFT*1.72,1)
		stash(models.MELEE[(i+1)%3],p+Vector3.RIGHT*1.72)

func set_active(slot):
	g.cancel()
	g.clear_aim()
	g.shooting=false
	g.pressed=false
	g.slot=slot
	if slot<3:
		selected=slot
		g.last_gun=slot
	g.rig.equip(slot)
	g.rig.refresh()

func drop_gun(slot,switch_after=true):
	if not equipped(slot): return false
	var key=guns[slot]
	var at=drop_position()
	for mod in mounts[slot].values():
		bag.erase(mod)
		stash(mod,drop_position())
	mounts[slot].clear()
	var cap=g.profile(slot).capacity
	var excess=maxi(0,g.ammo[slot]-cap)
	return_rounds(g.profile(slot).pool,excess)
	stash(key,at,g.ammo[slot]-excess)
	guns[slot]=""
	fire_modes[slot]=0
	g.ammo[slot]=0
	if switch_after:
		var other=-1
		for i in 3:
			if equipped(i):
				other=i
				break
		if g.last_gun==slot: g.last_gun=maxi(0,other)
		if g.slot==slot: set_active(other if other>=0 else 5)
		message="Đã thả "+g.Weapons.get_stats(key).name+" và phụ kiện."
		g.combat.sound("metal")
	return true

func take_gun(id,slot):
	if g.task!="" or g.primed: return reject("Hoàn tất thao tác hiện tại trước.")
	var data=finds[id]
	if slot==-1: slot=pickup_slot(id)
	if not accepts(data.item,slot): return reject("Súng chính dùng ô 1 hoặc 2. Súng lục dùng ô 3.")
	if equipped(slot): drop_gun(slot,false)
	guns[slot]=data.item
	g.ammo[slot]=data.ammo
	fire_modes[slot]=data.get("mode",0)
	for field in data.get("mounts",{}):
		var part=data.mounts[field]
		if part in bag or not compatible(part,family(slot)):
			stash(part,drop_position())
		else:
			mounts[slot][field]=part
			bag[part]=true
	var extra=maxi(0,g.ammo[slot]-capacity(slot))
	g.ammo[slot]-=extra
	return_rounds(g.profile(slot).pool,extra)
	remove_source(id)
	set_active(slot)
	message="Đã nhặt "+g.profile(slot).name+"."
	return true

func durability(id):
	if id in finds: return finds[id].hp
	return life[kind(id)]

func setup(game):
	g=game
	var w=g.world
	if g.survival:
		add_child(rack_items)
		add_child(drop)
		drop.setup(game)
		reset()
		return
	w.solid(RACK+Vector3.UP*0.42,Vector3(1.45,0.84,0.73))
	w.part(self,RACK+Vector3.UP*0.42,Vector3(1.42,0.83,0.71),"334946")
	for y in [0.08,0.75]:
		w.part(self,RACK+Vector3.UP*y,Vector3(1.48,0.12,0.76),"243333")
	for side in [-1,1]:
		w.part(self,RACK+Vector3(side*0.53,0.43,0),Vector3(0.085,0.85,0.78),"d89336")
	for i in 3:
		w.part(self,RACK+Vector3(-0.19+i*0.19,0.44,0.369),Vector3(0.087,0.24,0.022),"ffbe49",0,Vector3(0,0,-0.39))
	add_child(rack_items)
	rack_items.position=RACK+Vector3(0,0.85,0)
	var helmet=models.place(rack_items,"heavy")
	helmet.position=Vector3(-0.34,-helmet.get_aabb().position.y,0)
	var pack=models.place(rack_items,"pack1")
	pack.rotation.x=PI/2
	pack.position=Vector3(0.24,pack.get_aabb().end.z,0)
	add_child(drop)
	drop.setup(game)
	reset()

func reset():
	open=false
	loot_source=""
	selected=0
	armor.clear()
	bag.clear()
	mounts=[{},{},{}]
	life.clear()
	for item in PROTECT: life[item]=ITEMS[item][4]
	rack_items.visible=true
	for marker in ground.values(): marker.queue_free()
	ground.clear()
	for box in crates.values(): box.node.queue_free()
	crates.clear()
	crate_items.clear()
	pending_claims.clear()
	stacks.clear()
	drop.reset()
	rack.clear()
	finds.clear()
	serial=0
	fire_modes.fill(0)
	if g.survival:
		guns.fill("")
		models.choices["melee"]=0
		scattering=true
		scatter()
		scattering=false
		return
	for id in ITEMS:
		if id not in RARE and id!="pack2": rack.append(id)
	update_rack()
	place("pack2",Vector3(-1.8,0,-0.55))

func update_rack():
	rack_items.visible=not rack.is_empty()
	for part in rack_items.get_children(): part.visible=String(part.name) in rack

func drop_position():
	var angle=ground.size()*2.4
	var p=g.body.position+Vector3(cos(angle),0,sin(angle))*0.65
	if g.survival:
		if not g.combat.ray(g.body.position+Vector3.UP*0.4,p+Vector3.UP*0.4,1).is_empty(): p=g.body.position
		var hit=g.combat.ray(p+Vector3.UP*0.65,p+Vector3.DOWN*80,1)
		if not hit.is_empty(): p=hit.position
	return p

func place(id,at):
	var node=Node3D.new()
	ground[id]=node
	add_child(node)
	node.position=at
	var item=kind(id)
	if item=="kits": item="aid"
	var height=0.14
	if item=="drink":
		g.world.part(node,Vector3.UP*0.113,Vector3(0.132,0.226,0.132),"acb9ba",10)
		g.world.part(node,Vector3.UP*0.113,Vector3(0.139,0.19,0.139),"1488ad",10)
		g.world.part(node,Vector3.UP*0.113,Vector3(0.143,0.036,0.143),"ffc845",10,Vector3(0,0,0.4))
	elif is_melee(id):
		var part=models.spawn(node,item)
		part.rotation.z=PI/2
		part.position=Vector3(part.get_aabb().get_center().y,0.04-part.get_aabb().position.x,0)
	elif is_weapon(id):
		var mesh=models.spawn(node,item)
		if item=="gun0": models.spawn(node,"gun0_stock")
		if item in ["gun0","gun1"]: models.spawn(node,item+"_mag")
		var pivot=Node3D.new()
		node.add_child(pivot)
		for child in node.get_children():
			if child!=pivot: child.reparent(pivot,false)
		pivot.rotation.y=PI/2
		pivot.position=Vector3(-mesh.get_aabb().get_center().z,0.08-mesh.get_aabb().position.y,0)
		height=0.44
	elif item in models.VARIANTS:
		var part=models.place(node,item)
		part.rotation.y=PI if item in PACKS else 0
		var bounds=part.get_aabb()
		part.position.y=0.012-bounds.position.y
		height=bounds.size.y
	else:
		g.world.part(node,Vector3.UP*0.069,Vector3(0.35,0.14,0.24),"304a4e")
		g.world.part(node,Vector3.UP*0.105,Vector3(0.09,0.077,0.25),"ffac35")
	g.world.part(node,Vector3.UP*maxf(0.53,height+0.14),Vector3(0.13,0.13,0.13),"ffbc40",4,Vector3(0,0,PI*0.25))

	for child in node.find_children("*","MeshInstance3D",true,false):
		child.visibility_range_end=58

func change_model(id,index,destination=-1):
	if g.survival: return
	if id in models.SUFFIX:
		var key=models.key(id,index)
		var gun=models.HELD.find(id) if destination==-1 else destination
		if not accepts(key,gun) or guns[gun]==key: return
		var incompatible=[]
		var needed=used()
		for mod in mounts[gun].values():
			if not compatible(mod,g.Weapons.family(key)):
				incompatible.append(mod)
				needed+=weight(mod)
		if needed>limit_space(): return reject("Cần thêm chỗ trong ba lô để tháo phụ kiện.")
		for mod in incompatible: mounts[gun].erase(ITEMS[mod][1])
		return_rounds(g.profile(gun).pool,g.ammo[gun])
		guns[gun]=key
		var pool=g.profile(gun).pool
		g.ammo[gun]=mini(capacity(gun),g.reserve[pool])
		g.reserve[pool]-=g.ammo[gun]
		fire_modes[gun]=0
		g.burst=0
	else: models.choices[id]=index
	for obj in ground.keys():
		var item=kind(obj)
		if item==id or (item=="kits" and id=="aid"):
			var old=ground[obj]
			place(obj,old.position)
			old.queue_free()
	g.rig.refresh()
	g.rig.pose(g,0.0)

func fill_drop():
	if g.survival:
		var offset=g.match_seed if g.online else (0 if g.testing else randi())
		var key=g.Weapons.AIRDROP[(drop.site+offset)%g.Weapons.AIRDROP.size()]
		var stats=g.Weapons.get_stats(key)
		var prefix="air_%d_" % drop.site
		var rifle=prefix+"rifle"
		var rounds=prefix+"ammo"
		finds[rifle]={"item":key,"ammo":stats.capacity}
		stacks[rounds]={"item":RESERVES[stats.pool],"count":stats.capacity*3}
		drop.stock.append_array([rifle,rounds])
		for item in EXCLUSIVE:
			var id=prefix+item
			finds[id]={"item":item,"hp":ITEMS[item][4] if item in PROTECT else -1}
			drop.stock.append(id)
		return
	for id in RARE:
		if not bag.has(id) and not ground.has(id):
			drop.stock.append(id)
			if id in PROTECT: life[id]=ITEMS[id][4]

func near():
	return not g.survival and g.body.position.distance_to(RACK)<2.5

func pickup_priority(id):
	if is_weapon(id) and not equipped(pickup_slot(id)): return -1.0
	if is_melee(id) and kind(id)==models.current("melee"): return 6.0
	if is_weapon(id) or kind(id) in bag: return 5.0
	return ground[id].position.distance_squared_to(g.body.position)

func nearby_boxes():
	var ids=[]
	if g.online and g.flight.phase!="ground": return ids
	for id in crates:
		if near_box(crates[id]): ids.append(id)
	ids.sort_custom(func(a,b):
		var p=g.body.position
		return p.distance_squared_to(crates[a].node.position)<p.distance_squared_to(crates[b].node.position))
	return ids

func select_source(id):
	loot_source=id
	g.hud.clear_drag()
	if id!="":
		message="Bấm để nhặt. Muốn thay súng, kéo vào ô 1, 2 hoặc 3."
	else:
		message="Kéo súng giữa ô 1 và 2 để đổi chỗ. Kéo ra ngoài kho để vứt."

func next_source():
	var ids=nearby_boxes()
	if ids.is_empty(): return
	ids.append("")
	select_source(ids[(ids.find(loot_source)+1)%ids.size()])

func visible_loot():
	if loot_source!="":
		if loot_source in crates and near_box(crates[loot_source]):
			return crates[loot_source].stock.duplicate()
		select_source("")
	return nearby(false)

func nearby(include_boxes=true):
	var result=[]
	if g.online and g.flight.phase!="ground": return result
	for id in ground:
		var p=ground[id].position
		if g.body.position.distance_squared_to(p)>4.2: continue
		if g.survival and not g.combat.ray(g.body.position+Vector3.UP*g.eye_height(),p+Vector3.UP*0.29,1).is_empty(): continue
		result.append(id)
	if g.survival:
		result.sort_custom(func(a,b): return pickup_priority(a)<pickup_priority(b))
	else: result.reverse()
	if include_boxes:
		for box_id in nearby_boxes():
			result.append_array(crates[box_id].stock)
	if drop.near(): result.append_array(drop.stock)
	if near(): result.append_array(rack)
	return result

func remove_source(id):
	if id in crate_items:
		var owner_id=crate_items[id]
		var box=crates[owner_id]
		crate_items.erase(id)
		box.stock.erase(id)
		if box.stock.is_empty():
			box.node.queue_free()
			crates.erase(owner_id)
	rack.erase(id)
	drop.stock.erase(id)
	if id in ground:
		ground[id].queue_free()
		ground.erase(id)
	stacks.erase(id)
	finds.erase(id)
	update_rack()

func toggle():
	open=not open
	if open:
		selected=g.slot if g.slot<3 else g.last_gun
		var ids=nearby_boxes()
		select_source(ids.front() if not ids.is_empty() else "")
	else:
		loot_source=""
		g.hud.clear_drag()
	g.pause_game(open)
	if not open:
		g.rig.refresh()
		g.rig.pose(g,0.0)

func weight(id):
	if id=="": return 0
	if g.survival: return 1
	if id=="helm": return 5
	if id=="vest": return 8
	if id=="titan": return 15
	return WEIGHT[ITEMS[id][1]]

func pack_space(id):
	return SURVIVAL_SLOTS.get(id,4) if g.survival else PACKS.get(id,18)

func limit_space():
	return pack_space(armor.get("pack",""))

func loose():
	var items=[]
	for id in bag:
		if owner(id)<0: items.append(id)
	return items

func used():
	var total=0
	for id in loose(): total+=weight(id)
	if g.survival:
		for item in RESERVES:
			if stock_count(item)>0: total+=1
	return total

func can_stack(item):
	return not g.survival or stock_count(item)>0 or used()<limit_space()

func return_rounds(pool,amount):
	if amount<=0: return
	var item=RESERVES[pool]
	if can_stack(item): change_stock(item,amount)
	else: stash(item,drop_position(),amount)

func owner(id):
	if id in armor.values(): return 3
	for i in 3:
		if id in mounts[i].values(): return i
	return -1

func wearable(id):
	return id in PROTECT or id in PACKS

func compatible(id,gun_family):
	return (ITEMS[id][2] & (1<<gun_family))!=0

func fits(id,gun):
	return wearable(id) or (equipped(gun) and compatible(id,family(gun)))

func reject(reason):
	message=reason
	return false

func kind(id):
	if id in finds: return finds[id].item
	return stacks[id].item if id in stacks else id

func label(id):
	if is_weapon(id): return g.Weapons.get_stats(kind(id)).name
	if is_melee(id): return models.title("melee",models.MELEE.find(kind(id)))
	var item=kind(id)
	return RESERVE_NAMES[RESERVES.find(item)] if item in RESERVES else ITEMS[item][0]

func stock_count(id):
	if id in stacks: return stacks[id].count
	if id=="drink": return g.drinks
	if id=="kits": return g.kits
	if kind(id)=="aid": return 2
	if kind(id)=="rounds": return 60
	return g.reserve[RESERVES.find(id)]

func change_stock(item,amount):
	if item=="drink": g.drinks+=amount
	elif item=="kits": g.kits+=amount
	else: g.reserve[RESERVES.find(item)]+=amount

func discard(id):
	if id is int: return drop_gun(id)
	if id not in RESERVES: return detach(id,true)
	var amount=stock_count(id)
	if amount<=0: return false
	# A pile stays where it was dropped, even after another supply pickup.
	if g.online: stash(id,drop_position(),amount)
	else:
		var pile="pile_%d" % Time.get_ticks_usec()
		stacks[pile]={"item":id,"count":amount}
		place(pile,drop_position())
	change_stock(id,-amount)
	message="Đã thả %s ×%d." % [label(id),amount]
	g.combat.sound("metal")
	return true

# Reserve on the server before mutating the bag. A rejected local swap releases the item.
func claim(id,destination,attach_only):
	if id in pending_claims: return false
	pending_claims[id]=[destination,attach_only]
	g.net.send({"op":"claim","key":id})
	message="Đang nhặt…"
	return false

func resolve_claim(id,ok):
	if not pending_claims.has(id): return
	var request=pending_claims[id]
	pending_claims.erase(id)
	if not ok:
		reject("Người khác đang nhặt món này.")
	else:
		authorized=id
		var success=false
		if g.hp>0 and id in nearby():
			success=attach(id,request[0]) if request[1] else pickup(id,request[0])
		else: reject("Vật phẩm ngoài tầm nhặt.")
		authorized=""
		g.net.send({"op":"commit","key":id,"ok":success})
		if success: g.combat.sound("metal")
	if not open: g.tell(message.to_upper())

func pickup(id,destination=-1):
	if destination==-1 and id in crate_items and is_weapon(id) and equipped(pickup_slot(id)):
		return reject("Kéo súng lục vào ô 3 để thay." if pickup_slot(id)==2 else "Đã đủ súng chính. Kéo vào ô 1 hoặc 2 để thay.")
	if id in stacks and not can_stack(kind(id)):
		return reject("Hết ô chứa đồ. Bỏ bớt một món hoặc tìm ba lô lớn hơn.")
	if g.online and authorized!=id and id in nearby(): return claim(id,destination,false)
	if id not in nearby(): return reject("Vật phẩm ngoài tầm nhặt.")
	if is_weapon(id): return take_gun(id,destination)
	if is_melee(id):
		if g.task!="" or g.primed: return reject("Hoàn tất thao tác trước.")
		var prior=models.current("melee")
		if prior==kind(id): return reject("Đã trang bị món cận chiến này.")
		message="Đã trang bị "+label(id)+"."
		models.choices["melee"]=models.MELEE.find(kind(id))
		stash(prior,ground[id].position if id in ground else drop_position())
		remove_source(id)
		set_active(5)
		return true
	if id in stacks:
		message="Đã nhặt %s ×%d." % [label(id),stock_count(id)]
		change_stock(kind(id),stock_count(id))
		remove_source(id)
		return true
	var base=kind(id)
	if wearable(base): return attach(id,selected)
	if base in bag: return reject("Bạn đã có "+ITEMS[base][0]+".")
	if used()+weight(base)>limit_space(): return reject("Ba lô đầy. Hãy trang bị hoặc bỏ bớt đồ.")
	remove_source(id)
	bag[base]=true
	message="Đã nhặt "+ITEMS[base][0]+"."
	return true

func pickup_one(id,destination=-1):
	if pickup(id,destination): g.combat.sound("metal")
	if not open: g.tell(message.to_upper())

func sync():
	for i in 3:
		if not equipped(i): continue
		var excess=maxi(0,g.ammo[i]-capacity(i))
		g.ammo[i]-=excess
		return_rounds(g.profile(i).pool,excess)
	g.combat.sound("click")
	g.rig.refresh()

func detach(id,to_ground=false):
	if not bag.has(id): return false
	var slot=ITEMS[id][1]
	var source=owner(id)
	if source==3: to_ground=true
	var cap=pack_space("") if slot=="pack" and source==3 else limit_space()
	var needed=used()+(weight(id) if source>=0 and not to_ground else 0)
	if needed>cap: return reject("Cần giải phóng thêm %d %s để tháo." % [needed-cap,"ô" if g.survival else "điểm sức chứa"])
	if source==3: armor.erase(slot)
	elif source>=0: mounts[source].erase(slot)
	if to_ground:
		bag.erase(id)
		if g.survival: stash(id,drop_position(),0,life.get(id,-1))
		else: place(id,drop_position())
	message=("Đã thả " if to_ground else "Đã tháo ")+ITEMS[id][0]+"."
	sync()
	return true

func attach(source_id,gun):
	if g.online and authorized!=source_id and source_id in nearby(): return claim(source_id,gun,true)
	var id=kind(source_id)
	if id not in ITEMS: return false
	if source_id in finds and bag.has(id) and not wearable(id): return reject("Đã mang phụ kiện này.")
	if not wearable(id) and not equipped(gun): return reject("Hãy nhặt súng cho ô này trước.")
	if not bag.has(source_id) and source_id not in nearby(): return reject("Vật phẩm ngoài tầm nhặt.")
	if not fits(id,gun): return reject("Không tương thích với "+g.profile(gun).name+".")
	var slot=ITEMS[id][1]
	var dest=3 if wearable(id) else gun
	var source=owner(id) if source_id==id else -1
	if dest==source: return reject("Đã lắp ở vị trí này.")
	var target=armor if dest==3 else mounts[gun]
	var replaced=target.get(slot,"")
	var next=used()+(0 if dest==3 else weight(replaced))-(weight(id) if source<0 and source_id==id and bag.has(id) else 0)
	var cap=pack_space(id) if id in PACKS else limit_space()
	if next>cap: return reject("Ba lô không đủ chỗ. Hãy bỏ bớt đồ trước.")
	if dest==3 and replaced!="":
		bag.erase(replaced)
		var p=ground[source_id].position if ground.has(source_id) else drop_position()
		if g.survival: stash(replaced,p,0,life.get(replaced,-1))
		else: place(replaced,p)
	if source>=0 and source<3: mounts[source].erase(slot)
	if source_id in finds and id in PROTECT: life[id]=finds[source_id].hp
	remove_source(source_id)
	bag[id]=true
	target[slot]=id
	if dest!=3: selected=dest
	message="Đã trang bị "+ITEMS[id][0]+"."
	if dest==3 and replaced!="": message+=" Đã thả "+ITEMS[replaced][0]+"."
	sync()
	return true

func use_item(id):
	if not bag.has(id): return pickup(id)
	if id=="aid" or id=="rounds":
		if g.online: g.net.send({"op":"open","item":id})
		if id=="aid": g.kits+=2
		else: g.reserve[0]+=60
		bag.erase(id)
		message="Đã chuyển "+ITEMS[id][0]+" vào dự trữ."
		return true
	if owner(id)==3 or owner(id)==selected: return detach(id)
	return attach(id,selected)

func stats(id,gun):
	if id in PACKS: return [pack_space(id)]
	if id in PROTECT: return [roundi(PROTECT[id]*100),life[id],ITEMS[id][4]]
	match id:
		"dot": return [1,100]
		"2x","4x","6x": return [int(id.left(1)),145]
		"brake": return [28,0,0]
		"silencer": return [0,13,0]
		"choke": return [0,0,45]
		"grip": return [22,0]
		"laser": return [0,40]
		"stock": return [48,38]
		"large": return [g.profile(gun).capacity+mag_bonus(gun),0]
		"fast": return [g.profile(gun).capacity,30]
	return []

func compare(source,old,gun):
	var id=kind(source)
	var field=ITEMS[id][1]
	if field=="supply": return []
	var labels={
		"head":[["Giảm sát thương","%"],["Độ bền hiện tại",""],["Độ bền tối đa",""]],
		"pack":[["Sức chứa"," ô" if g.survival else ""]],
		"optic":[["Phóng đại danh định","×"],["Thời gian vào ngắm"," ms"]],
		"tip":[["Giảm giật","%"],["Giảm âm"," dB"],["Thu hẹp chùm đạn","%"]],
		"rail":[["Giảm giật dọc","%"],["Giảm tản đạn bắn hông","%"]],
		"mag":[["Sức chứa"," viên"],["Giảm thời gian nạp","%"]],
		"stock":[["Giảm giật ngang","%"],["Tăng tốc hồi tâm","%"]]
	}
	var values=stats(id,gun)
	if id in PROTECT: values[1]=durability(source)
	var base=stats(old,gun)
	if base.is_empty():
		base=[g.profile(gun).capacity,0] if field=="mag" else {"pack":[pack_space("")],"optic":[1,145]}.get(field,[0,0,0])
	var rows=[]
	for i in values.size():
		var info=labels["head" if field=="body" else field][i]
		rows.append([info[0],base[i],values[i],info[1],-1 if field=="optic" and i==1 else 1])
	return rows

func has(id,weapon):
	return weapon>=0 and weapon<3 and mounts[weapon].get(ITEMS[id][1])==id

func mag_bonus(weapon):
	return [10,2,0][family(weapon)]

func reload_time(weapon):
	return [1.75,2.2,1.51][family(weapon)]*(0.7 if has("fast",weapon) else 1.0)

func capacity(weapon):
	return g.profile(weapon).capacity+(mag_bonus(weapon) if has("large",weapon) else 0)

func protect(damage,head):
	var slot="head" if head else "body"
	if not armor.has(slot): return damage
	var id=armor[slot]
	var absorbed=mini(life[id],roundi(damage*PROTECT[id]))
	life[id]=maxi(0,life[id]-damage)
	if life[id]<=0:
		armor.erase(slot)
		bag.erase(id)
		if id not in RARE and not g.survival:
			rack.append(id)
			life[id]=ITEMS[id][4]
			update_rack()
		g.rig.refresh()
		g.tell(LABELS[slot]+" ĐÃ VỠ")
	return damage-absorbed
