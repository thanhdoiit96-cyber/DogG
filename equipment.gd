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
	helmet(w,rack_items,Vector3(-0.32,0.036,0),true)
	w.part(rack_items,Vector3(0.27,0.1,0),Vector3(0.49,0.19,0.37),"657259")
	for z in [-0.1,0,0.1]:
		w.part(rack_items,Vector3(0.27,0.202,z),Vector3(0.42,0.03,0.048),"3c5246")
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
	place("pack2",Vector3(-1.8,0,-0.55))

func drop_position():
	var angle=ground.size()*2.4
	return g.body.position+Vector3(cos(angle),0,sin(angle))*0.58

func place(id,at):
	var node=Node3D.new()
	ground[id]=node
	add_child(node)
	node.position=at
	if id in PACKS:
		pack_mesh(g.world,node,id)
		node.position.y+=0.25
	elif id in ITEMS and ITEMS[id][1]=="head":
		helmet(g.world,node,Vector3.UP*0.091,id=="heavy")
	elif id in ITEMS and ITEMS[id][1]=="body":
		vest(g.world,node,id!="vest")
		node.position.y+=0.18
	else:
		g.world.part(node,Vector3.UP*0.069,Vector3(0.35,0.14,0.24),"304a4e")
		g.world.part(node,Vector3.UP*0.105,Vector3(0.09,0.077,0.25),"ffac35")
	g.world.part(node,Vector3.UP*0.53,Vector3(0.13,0.13,0.13),"ffbc40",4,Vector3(0,0,PI*0.25))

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
	rack_items.visible=not rack.is_empty()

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
			rack_items.visible=true
		g.rig.refresh()
		g.tell(LABELS[slot]+" ĐÃ VỠ")
	return damage-absorbed

static func pack_mesh(w,root,id):
	var tint={"pack1":"b7793e","pack2":"56694e","pack3":"345470"}[id]
	var h={"pack1":0.32,"pack2":0.4,"pack3":0.46}[id]
	w.part(root,Vector3.ZERO,Vector3(0.328,h,0.2),tint)
	w.part(root,Vector3(0,h*0.32,-0.01),Vector3(0.344,0.094,0.215),"23373b")
	w.part(root,Vector3(0,-0.065,-0.127),Vector3(0.263,0.155,0.09),tint)
	for s in [-1,1]:
		w.part(root,Vector3(0.095*s,0,-0.107),Vector3(0.031,h,0.035),"23373b")
		w.part(root,Vector3(0.095*s,0.047,-0.129),Vector3(0.043,0.035,0.022),"e8ad53")
		w.part(root,Vector3(0.179*s,-0.065,0),Vector3(0.055,0.178,0.143),tint)
	for j in int(id.right(1)):
		w.part(root,Vector3((j-(int(id.right(1))-1)*0.5)*0.049,-0.05,-0.177),Vector3(0.025,0.053,0.013),"ffd574")

static func helmet(w,root,at,heavy):
	var tint="415247" if heavy else "96754b"
	w.part(root,at,Vector3(0.246,0.105,0.282),tint,10)
	w.part(root,at+Vector3.UP*0.061,Vector3(0.194,0.058,0.226),tint,10)
	w.part(root,at-Vector3.UP*0.038,Vector3(0.258,0.025,0.296),"232f30",10)
	w.part(root,at+Vector3(0,-0.036,0.117),Vector3(0.199,0.023,0.105),tint)
	if heavy:
		for side in [-1,1]:
			w.part(root,at+Vector3(side*0.106,-0.06,0),Vector3(0.037,0.096,0.084),"2f3a35")
		w.part(root,at+Vector3(0,0.005,-0.137),Vector3(0.089,0.029,0.017),"d7a445")

static func vest(w,root,heavy):
	var tint="485c50" if heavy else "927142"
	for side in [-1,1]:
		w.part(root,Vector3(0,0.018,side*0.129),Vector3(0.369,0.326,0.074),tint)
		w.part(root,Vector3(side*0.126,0.177,0),Vector3(0.068,0.068,0.258),tint)
		w.part(root,Vector3(side*0.166,-0.033,0),Vector3(0.055,0.159,0.266),"353e36")
	for i in 3:
		w.part(root,Vector3(0,0.066-i*0.071,-0.172),Vector3(0.307,0.031,0.021),"263a34")
		w.part(root,Vector3(0.103*(i-1),-0.042,0.183),Vector3(0.086,0.13,0.063),tint)
	w.part(root,Vector3(0,0.129,-0.17),Vector3(0.148,0.038,0.024),"f0ae4d")

static func accessory(w,root,kit,length):
	var axis=Vector3(PI/2,0,0)
	var optic=kit.get("optic","")
	if optic=="dot":
		w.part(root,Vector3(0,0.136,0.046),Vector3(0.083,0.085,0.041),"23373b")
		w.part(root,Vector3(0,0.147,0.024),Vector3(0.061,0.048,0.006),"4ca9ad")
	elif optic!="":
		var size=0.34 if optic=="6x" else (0.29 if optic=="4x" else 0.185)
		w.part(root,Vector3(0,0.146,0.056),Vector3(0.096,size,0.096),"192630",10,axis)
		for sign_z in [-1,1]:
			var at=Vector3(0,0.146,0.056+sign_z*size*0.5)
			w.part(root,at,Vector3(0.115,0.06,0.115),"31444a",10,axis)
			w.part(root,at+Vector3(0,0,sign_z*0.031),Vector3(0.086,0.006,0.086),"458a94",10,axis)
	if kit.get("rail")=="grip":
		w.part(root,Vector3(0,-0.09,0.318),Vector3(0.073,0.166,0.071),"223236",7)
	if kit.get("rail")=="laser":
		w.part(root,Vector3(-0.059,0.034,0.228),Vector3(0.048,0.121,0.048),"333b40",6,axis)
		w.part(root,Vector3(-0.059,0.034,0.291),Vector3(0.027,0.01,0.027),"ff4220",6,axis)
	if kit.has("stock"):
		w.part(root,Vector3(0,-0.01,-0.236),Vector3(0.092,0.14,0.034),"36494b")
	if kit.has("mag"):
		var at=Vector3(0,-0.217,0.167) if length<0.7 and length>0.5 else Vector3(0,-0.035,0.145)
		w.part(root,at,Vector3(0.088,0.104 if kit.mag=="large" else 0.045,0.11),"344a4e" if kit.mag=="large" else "f7af52")
	if kit.has("tip"):
		var extra={"silencer":0.206,"brake":0.097,"choke":0.074}[kit.tip]
		w.part(root,Vector3(0,0.066,length+extra*0.5),Vector3(0.073,extra,0.073),"273739",8,axis)
		if kit.tip=="brake":
			for i in 3:
				w.part(root,Vector3(0,0.066,length+0.02+i*0.03),Vector3(0.081,0.013,0.081),"111b20",8,axis)
		length+=extra
	return length
