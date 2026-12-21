extends Node3D

# Each catalog entry has one physical copy. Bits 1/2/4 select compatible guns.
const ITEMS={
	"pack1":["Ba lô cấp 1","pack",0,"72 điểm sức chứa"],
	"pack2":["Ba lô cấp 2","pack",0,"96 điểm sức chứa"],
	"pack3":["Ba lô cấp 3","pack",0,"128 điểm sức chứa"],
	"titan":["Giáp đặc nhiệm","body",0,"Chặn 60% sát thương thân",210],
	"6x":["Ống ngắm 6×","optic",1,"Phóng đại 6×"],
	"aid":["Túi y tế ×2","supply",0,"Thêm hai lượt hồi máu"],
	"rounds":["Đạn Carbine ×60","supply",0,"Thêm 60 viên dự trữ"],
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
const RARE=["pack3","6x","titan","aid","rounds"]
var drop=preload("res://airdrop.gd").new()
var rack=[]
var ground={}
const RESERVES=["ammo0","ammo1","ammo2","ammo3","ammo4","kits"]
const RESERVE_NAMES=["Đạn Carbine","Đạn Shotgun","Đạn Revolver","Lựu đạn","Lựu đạn khói","Túi y tế"]
var stacks={}
var rack_items=Node3D.new()

func setup(game):
	g=game
	var w=g.world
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
	selected=0
	armor.clear()
	bag.clear()
	mounts=[{},{},{}]
	life.clear()
	for item in PROTECT: life[item]=ITEMS[item][4]
	rack_items.visible=true
	for marker in ground.values(): marker.queue_free()
	ground.clear()
	stacks.clear()
	drop.reset()
	rack.clear()
	for id in ITEMS:
		if id not in RARE and id!="pack2": rack.append(id)
	update_rack()
	place("pack2",Vector3(-1.8,0,-0.55))

func update_rack():
	rack_items.visible=not rack.is_empty()
	for part in rack_items.get_children(): part.visible=String(part.name) in rack

func drop_position():
	var angle=ground.size()*2.4
	return g.body.position+Vector3(cos(angle),0,sin(angle))*0.58

func place(id,at):
	var node=Node3D.new()
	ground[id]=node
	add_child(node)
	node.position=at
	var item=kind(id)
	if item=="kits": item="aid"
	var height=0.14
	if item in models.VARIANTS:
		var part=models.place(node,item)
		part.rotation.y=PI if item in PACKS else 0
		var bounds=part.get_aabb()
		part.position.y=0.012-bounds.position.y
		height=bounds.size.y
	else:
		g.world.part(node,Vector3.UP*0.069,Vector3(0.35,0.14,0.24),"304a4e")
		g.world.part(node,Vector3.UP*0.105,Vector3(0.09,0.077,0.25),"ffac35")
	g.world.part(node,Vector3.UP*maxf(0.53,height+0.14),Vector3(0.13,0.13,0.13),"ffbc40",4,Vector3(0,0,PI*0.25))

func change_model(id,index):
	models.choices[id]=index
	for obj in ground.keys():
		var item=kind(obj)
		if item==id or (item=="kits" and id=="aid"):
			var old=ground[obj]
			place(obj,old.position)
			old.queue_free()
	g.rig.refresh()
	g.rig.pose(g,0.0)

func fill_drop():
	for id in RARE:
		if not bag.has(id) and not ground.has(id):
			drop.stock.append(id)
			if id in PROTECT: life[id]=ITEMS[id][4]

func near():
	return g.body.position.distance_to(RACK)<2.5

func nearby():
	var result=[]
	for id in ground:
		if g.body.position.distance_to(ground[id].position)<2.05: result.append(id)
	result.reverse()
	if drop.near(): result.append_array(drop.stock)
	if near(): result.append_array(rack)
	return result

func remove_source(id):
	rack.erase(id)
	drop.stock.erase(id)
	if id in ground:
		ground[id].queue_free()
		ground.erase(id)
		stacks.erase(id)
	update_rack()

func toggle():
	open=not open
	g.hud.clear_drag()
	if open:
		selected=g.slot if g.slot<3 else g.last_gun
		message="Bấm từng món để nhặt. Kéo ra ngoài kho để vứt."
	g.pause_game(open)
	if not open:
		g.rig.refresh()
		g.rig.pose(g,0.0)

func weight(id):
	if id=="": return 0
	if id=="helm": return 5
	if id=="vest": return 8
	if id=="titan": return 15
	return WEIGHT[ITEMS[id][1]]

func limit_space():
	return PACKS.get(armor.get("pack",""),18)

func loose():
	var items=[]
	for id in bag:
		if owner(id)<0: items.append(id)
	return items

func used():
	var total=0
	for id in loose(): total+=weight(id)
	return total

func owner(id):
	if id in armor.values(): return 3
	for i in 3:
		if id in mounts[i].values(): return i
	return -1

func wearable(id):
	return id in PROTECT or id in PACKS

func fits(id,gun):
	return wearable(id) or (gun>=0 and gun<3 and (ITEMS[id][2] & (1<<gun))!=0)

func reject(reason):
	message=reason
	return false

func kind(id):
	return stacks[id].item if id in stacks else id

func label(id):
	var item=kind(id)
	return RESERVE_NAMES[RESERVES.find(item)] if item in RESERVES else ITEMS[item][0]

func stock_count(id):
	if id in stacks: return stacks[id].count
	if id=="kits": return g.kits
	if id=="aid": return 2
	if id=="rounds": return 60
	return g.reserve[RESERVES.find(id)]

func change_stock(item,amount):
	if item=="kits": g.kits+=amount
	else: g.reserve[RESERVES.find(item)]+=amount

func discard(id):
	if id not in RESERVES: return detach(id,true)
	var amount=stock_count(id)
	if amount<=0: return false
	# A pile stays where it was dropped, even after another supply pickup.
	var pile="pile_%d" % Time.get_ticks_usec()
	stacks[pile]={"item":id,"count":amount}
	place(pile,drop_position())
	change_stock(id,-amount)
	message="Đã thả %s ×%d." % [label(id),amount]
	g.combat.sound("metal")
	return true

func pickup(id):
	if id not in nearby(): return reject("Vật phẩm ngoài tầm nhặt.")
	if id in stacks:
		message="Đã nhặt %s ×%d." % [label(id),stock_count(id)]
		change_stock(kind(id),stock_count(id))
		remove_source(id)
		return true
	if id in PACKS and PACKS[id]>limit_space(): return attach(id,selected)
	if used()+weight(id)>limit_space(): return reject("Ba lô đầy. Hãy trang bị hoặc bỏ bớt đồ.")
	remove_source(id)
	bag[id]=true
	message="Đã nhặt "+ITEMS[id][0]+"."
	return true

func pickup_one(id):
	if pickup(id): g.combat.sound("metal")
	if not open: g.tell(message.to_upper())

func sync():
	for i in 3:
		var excess=maxi(0,g.ammo[i]-capacity(i))
		g.ammo[i]-=excess
		g.reserve[i]+=excess
	g.combat.sound("click")
	g.rig.refresh()

func detach(id,to_ground=false):
	if not bag.has(id): return false
	var slot=ITEMS[id][1]
	var source=owner(id)
	var cap=18 if slot=="pack" and source==3 else limit_space()
	var needed=used()+(weight(id) if source>=0 and not to_ground else 0)
	if needed>cap: return reject("Không thể tháo. Cần giải phóng %d điểm sức chứa." % (needed-cap))
	if source==3: armor.erase(slot)
	elif source>=0: mounts[source].erase(slot)
	if to_ground:
		bag.erase(id)
		place(id,drop_position())
	message=("Đã thả " if to_ground else "Đã tháo ")+ITEMS[id][0]+"."
	sync()
	return true

func attach(id,gun):
	if not bag.has(id) and id not in nearby(): return reject("Vật phẩm ngoài tầm nhặt.")
	if not fits(id,gun): return reject("Không tương thích với "+g.NAMES[gun]+".")
	var slot=ITEMS[id][1]
	var dest=3 if wearable(id) else gun
	var source=owner(id)
	if dest==source: return reject("Đã lắp ở vị trí này.")
	var target=armor if dest==3 else mounts[gun]
	var replaced=target.get(slot,"")
	var next=used()+weight(replaced)-(weight(id) if source<0 and bag.has(id) else 0)
	if next>PACKS.get(id,limit_space()): return reject("Không đủ chỗ trong ba lô để cất món cũ.")
	if source>=0 and source<3: mounts[source].erase(slot)
	remove_source(id)
	bag[id]=true
	target[slot]=id
	if dest!=3: selected=dest
	message="Đã trang bị "+ITEMS[id][0]+"."
	sync()
	return true

func use_item(id):
	if not bag.has(id): return pickup(id)
	if id=="aid" or id=="rounds":
		if id=="aid": g.kits+=2
		else: g.reserve[0]+=60
		bag.erase(id)
		message="Đã chuyển "+ITEMS[id][0]+" vào dự trữ."
		return true
	if owner(id)==3 or owner(id)==selected: return detach(id)
	return attach(id,selected)

func stats(id,gun):
	if id in PACKS: return [PACKS[id]]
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
		"large": return [g.CAP[gun]+[10,2,0][gun],0]
		"fast": return [g.CAP[gun],30]
	return []

func compare(id,old,gun):
	var field=ITEMS[id][1]
	if field=="supply": return []
	var labels={
		"head":[["Giảm sát thương","%"],["Độ bền hiện tại",""],["Độ bền tối đa",""]],
		"pack":[["Sức chứa",""]],
		"optic":[["Phóng đại danh định","×"],["Thời gian vào ngắm"," ms"]],
		"tip":[["Giảm giật","%"],["Giảm âm"," dB"],["Thu hẹp chùm đạn","%"]],
		"rail":[["Giảm giật dọc","%"],["Giảm tản đạn bắn hông","%"]],
		"mag":[["Sức chứa"," viên"],["Giảm thời gian nạp","%"]],
		"stock":[["Giảm giật ngang","%"],["Tăng tốc hồi tâm","%"]]
	}
	var values=stats(id,gun)
	var base=stats(old,gun)
	if base.is_empty():
		base={"pack":[18],"mag":[g.CAP[gun],0],"optic":[1,145]}.get(field,[0,0,0])
	var rows=[]
	for i in values.size():
		var info=labels["head" if field=="body" else field][i]
		rows.append([info[0],base[i],values[i],info[1],-1 if field=="optic" and i==1 else 1])
	return rows

func has(id,weapon):
	return weapon>=0 and weapon<3 and mounts[weapon].get(ITEMS[id][1])==id

func capacity(weapon):
	return g.CAP[weapon]+([10,2,0][weapon] if has("large",weapon) else 0)

func protect(damage,head):
	var slot="head" if head else "body"
	if not armor.has(slot): return damage
	var id=armor[slot]
	var absorbed=mini(life[id],roundi(damage*PROTECT[id]))
	life[id]=maxi(0,life[id]-damage)
	if life[id]<=0:
		armor.erase(slot)
		bag.erase(id)
		if id not in RARE:
			rack.append(id)
			life[id]=ITEMS[id][4]
			update_rack()
		g.rig.refresh()
		g.tell(LABELS[slot]+" ĐÃ VỠ")
	return damage-absorbed
