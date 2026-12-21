extends Control
var g
const INK=Color("101e28ed")
const NIGHT=Color("111b25cf")
const PAPER=Color("fff5dd")
const GOLD=Color("ffc054")
const LIGHT=Color("c4cfd1")
const TEAL=Color("67e6bf")
const RED=Color("ff6748")
const logo=preload("res://sun.svg")
var font=SystemFont.new()
var bold=SystemFont.new()
var width
var height
var cx
var cy
func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	font.font_names=PackedStringArray(["Segoe UI","Arial"])
	bold.font_names=font.font_names
	bold.font_weight=800

func txt(s,x,y,sz=16,col=PAPER,align=0,heavy=true,shadow=false):
	var face=bold if heavy else font
	var p=Vector2(x,y)
	p.x-=face.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*align
	if shadow: draw_string_outline(face,p,str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,sz,4,Color("122031aa"))
	draw_string(face,p,str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func box(x,y,w,h,col):
	draw_rect(Rect2(x,y,w,h),col)

func panel(x,y,w,h,color=INK):
	var points=PackedVector2Array([Vector2(x+9,y),Vector2(x+w,y),Vector2(x+w,y+h-9),Vector2(x+w-9,y+h),Vector2(x,y+h),Vector2(x,y+9)])
	draw_colored_polygon(points,color)

func keycap(s,x,y,w=30,col=PAPER):
	box(x,y,w,23,col)
	txt(s,x+w/2.0,y+17,14,INK,0.5)

func compass():
	var heading=fposmod(-rad_to_deg(g.yaw+g.free_yaw),360)
	for i in range(floori(heading/5)-10,floori(heading/5)+11):
		var x=cx+(i*5-heading)*4.5
		var angle=posmod(i*5,360)
		if angle%45==0:
			txt(["N","NE","E","SE","S","SW","W","NW"][angle/45],x,32,18,PAPER,0.5,true,true)
		elif angle%15==0: txt(angle,x,32,13,PAPER,0.5,true,true)
		box(x,38,1.7,9 if i%3==0 else 5,NIGHT)
	draw_colored_polygon(PackedVector2Array([Vector2(cx-6,58),Vector2(cx+6,58),Vector2(cx,47)]),GOLD)

func crosshair(c):
	if g.primed:
		panel(cx-64,cy+45,128,33)
		txt(("%.1f s" % (3.5-g.cooking)) if g.slot==3 else "THẢ ĐỂ NÉM",cx,cy+67,16,GOLD,0.5)
	if Input.is_key_pressed(KEY_ALT) or g.task in ["vault","switch"]: return
	var center=Vector2(cx,cy)
	if (g.gear.has("2x",g.slot) or g.gear.has("4x",g.slot) or g.gear.has("6x",g.slot)) and g.ads>0.94:
		var radius=height*0.36
		draw_arc(center,radius,0,TAU,128,INK,12,true)
		draw_arc(center,radius+10,0,TAU,128,NIGHT,5,true)
		for i in 4:
			var d=Vector2.from_angle(i*PI/2)
			draw_line(center+d*22,center+d*radius,INK,1.6,true)
			for j in range(1,6):
				var at=center+d*j*radius/6
				draw_line(at+d.orthogonal()*5,at-d.orthogonal()*5,INK,2)
	var gap=5+g.spread()*580+(8 if g.slot==1 else 0)
	if g.slot<3 and g.task=="":
		for i in 4:
			var d=Vector2.from_angle(i*PI/2)
			var a=center+d*gap
			var b=a+d*(5 if g.ads>0.8 else 10)
			draw_line(a,b,INK,4.1,true)
			draw_line(a,b,PAPER,2,true)
	draw_circle(center,3,INK)
	draw_circle(center,1.9,GOLD if g.ads>0.8 else Color.WHITE)
	if g.gear.has("dot",g.slot) and g.ads>0.8:
		draw_circle(center,3.2,RED)
		draw_arc(center,21,0,TAU,32,RED,2,true)
	if g.gear.has("laser",g.slot) and g.ads<0.8:
		draw_circle(center,2.6,RED)
	if c.hit_timer>0:
		for i in 4:
			var d=Vector2.from_angle(i*PI/2+PI/4)
			draw_line(center+d*9,center+d*19,INK,5,true)
			draw_line(center+d*9,center+d*19,RED if c.lethal else PAPER,3,true)
		var marker="HẠ BIA" if c.lethal else str(c.number)
		if c.headshot: marker+="  ·  HEADSHOT"
		txt(marker,cx+28,cy-22+c.hit_timer*32,19,RED if c.lethal else PAPER,0,true,true)
	if c.player_flash>0:
		var red=Color(0.93,0.09,0.04,c.player_flash*0.44)
		box(0,0,width,height,red)
		draw_arc(center,91,c.direction-1.9,c.direction-1.24,24,RED,6,true)
	if g.ads>0.8:
		txt("%d m" % roundi(g.camera.position.distance_to(g.range_point)),cx,cy+53,14,PAPER,0.5,true,true)
		if not g.moving: txt("NÍN THỞ" if g.steady else "SHIFT   NÍN THỞ",cx,cy+83,13,GOLD if g.steady else PAPER,0.5,true,true)

func weapon_icon(x,y,slot):
	box(x-8,y-6,125,42,Color("b7c5c7"))
	thumbnail(g.gear.models.HELD[slot],Rect2(x-4,y-4,117,38))

func status():
	var y=height-115
	panel(30,y,278,86)
	var state=["ĐỨNG","NGỒI THẤP","NẰM SẤP"][g.stance]
	if g.crawling: state="ĐANG BÒ"
	elif g.running: state="CHẠY NHANH"
	elif g.stance==1 and g.moving: state="ĐI KHOM"
	txt(state,48,y+26,14,PAPER)
	txt("HP",228,y+26,13,LIGHT)
	txt(g.hp,289,y+27,21,TEAL if g.hp>30 else RED,1)
	box(48,y+37,242,11,Color("49525b"))
	box(48,y+37,g.hp*2.42,11,TEAL if g.hp>30 else RED)
	box(48,y+54,242,4,Color("49525b"))
	box(48,y+54,g.stamina*2.42,4,GOLD)
	txt("H    CỨU THƯƠNG   ×%d" % g.kits,48,y+76,13,LIGHT)
	txt("F5   ĐẶT LẠI",289,y+76,13,LIGHT,1)
	var x=width-332
	panel(x,y,302,86)
	keycap(str(g.slot+1),x+14,y+13,24,GOLD)
	txt(g.NAMES[g.slot] if g.slot!=5 else ["CHẢO","BÚA","CUỐC","XẺNG"][g.gear.models.choices.get("melee",0)],x+47,y+30,17)
	weapon_icon(x+22,y+46,g.slot)
	if g.slot<3:
		txt("%02d" % g.ammo[g.slot],x+225,y+49,43,GOLD if g.ammo[g.slot]>0 else RED,1)
		txt("/ %d" % g.reserve[g.slot],x+235,y+47,17,LIGHT)
		txt(g.MODES[g.mode] if g.slot==0 else "TỪNG VIÊN",x+282,y+71,13,PAPER,1)
	elif g.slot<5:
		txt("× %d" % g.reserve[g.slot],x+278,y+50,32,GOLD,1)
	else: txt("CẬN CHIẾN",x+282,y+51,16,GOLD,1)
	if g.task in ["reload","heal"]:
		panel(cx-105,cy+75,210,44)
		txt("THAY ĐẠN" if g.task=="reload" else "HỒI MÁU",cx,cy+100,15,PAPER,0.5)
		box(cx-93,cy+107,186*g.action_fraction(),4,GOLD)
	panel(30,y-40,278,34,NIGHT)
	for i in 2:
		var slot_name=["head","body"][i]
		var id=g.gear.armor.get(slot_name,"")
		var value="—" if id=="" else str(g.gear.life[id])
		txt(g.gear.LABELS[slot_name]+"   "+value,48+126*i,y-17,14,LIGHT if id=="" else TEAL)
	if g.slot<3 and not g.gear.mounts[g.slot].is_empty():
		var kit=g.gear.mounts[g.slot]
		panel(x,y-40,302,34,NIGHT)
		for i in 5:
			var k=["optic","tip","rail","mag","stock"][i]
			var label={"6x":"6×","dot":"RED","2x":"2×","4x":"4×","brake":"BÙ","silencer":"GIẢM","choke":"CHOKE","grip":"TAY","laser":"LASER","large":"MỞ","fast":"NHANH","stock":"BÁNG"}
			txt(label.get(kit.get(k,""),"·"),x+33+i*59,y-18,12,TEAL if kit.has(k) else LIGHT,0.5)
	var msg=""
	var nearby=g.gear.nearby()
	if not nearby.is_empty() and g.ads<0.1 and not g.moving:
		msg="F   "+g.gear.label(nearby.front())+"     ·     TAB   KHO"
	panel(30,y-76,170,31,NIGHT)
	txt("BA LÔ    %d / %d" % [g.gear.used(),g.gear.limit_space()],48,y-55,14,TEAL)
	drop_marker()
	if nearby.is_empty() and g.near_supply(): msg="F    TIẾP TẾ ĐẠN VÀ THUỐC"
	if g.slot<3 and g.ammo[g.slot]==0 and g.task=="": msg="R    THAY ĐẠN"
	if g.note_time>0: msg=g.note
	if msg!="":
		panel(cx-152,height-99,304,39)
		txt(msg,cx,height-73,15,GOLD,0.5)

func menu():
	box(0,0,width,height,Color("0b1725ac"))
	var x=cx-476
	var y=cy-290
	panel(x,y,952,580,Color("12212bfa"))
	box(x+27,y+27,6,45,GOLD)
	txt("RED MESA    /    ĐIỀU KHIỂN",x+50,y+60,28)
	txt("SÂN TẬP    01",x+916,y+57,15,GOLD,1)
	var lists=[
		[["W A S D","Di chuyển"],["Shift / Ctrl","Chạy nhanh / đi chậm"],["C / Z","Ngồi / nằm · WASD để bò"],["Space","Nhảy hoặc vượt thùng thấp"],["Q / E","Nghiêng trái / phải"],["Alt","Giữ để nhìn quanh"],["V / T","Đổi góc nhìn / đổi vai"],["=","Tự động chạy"],["F","Tiếp tế ở thùng dấu cộng"],["H","Hồi máu"]],
		[["Chuột trái","Bắn / giữ rồi thả để ném"],["Chuột phải","Giữ ngắm / hủy ném"],["1 / 2 / 3","Súng trường / shotgun / súng lục"],["4 / 5 / G","Lựu đạn nổ / khói / đổi loại"],["6 / X","Rút / cất vũ khí cận chiến"],["M / giữa","Đánh nhanh"],["R / B","Thay đạn / đổi chế độ súng trường"],["F2","Bật hoặc tắt bia bắn trả"],["F5","Đặt lại sân tập"],["Esc / F1","Tạm dừng / tiếp tục"]]]
	for col in 2:
		for i in lists[col].size():
			var pos=x+33+col*451
			var row=y+100+i*37
			var pair=lists[col][i]
			txt(pair[0],pos,row+20,16,GOLD)
			txt(pair[1],pos+115,row+20,17,PAPER,0,false)
			box(pos,row+31,422,1,Color("ffffff17"))
	txt("F3   MẪU 3D     •     TAB   TRANG BỊ",x+914,y+497,15,TEAL,1)
	txt("Low poly security guard © Jose Manuel   ·   CC BY 4.0   ·   Đã thêm khung xương và hoạt ảnh",x+33,y+497,14,LIGHT,0,false)
	keycap("ENTER",x+33,y+525,67,GOLD)
	txt("TIẾP TỤC",x+112,y+542,15)
	txt("X    THOÁT GAME",x+914,y+542,15,LIGHT,1)

func _draw():
	width=size.x
	height=size.y
	cx=width/2
	cy=height/2
	var c=g.combat
	if gallery_open:
		gallery()
		return
	if g.gear.open:
		inventory()
		return
	if g.paused:
		menu()
		return
	panel(30,26,237,68)
	draw_texture_rect(logo,Rect2(39,34,52,52),false)
	txt("RED MESA",104,57,23)
	txt("BIA BẮN TRẢ" if c.hostile else "LUYỆN TẬP",105,79,14,RED if c.hostile else GOLD)
	panel(30,100,237,35,NIGHT)
	txt("HẠ  %02d" % c.kills,47,123,15)
	txt("TRÚNG  %d%%" % roundi(c.hits*100.0/maxi(c.shots,1)),249,123,15,TEAL,1)
	compass()
	panel(width-225,26,195,140,NIGHT)
	keycap("F3",width-209,131,30,TEAL)
	txt("MẪU 3D",width-166,148,15)
	keycap("TAB",width-209,100,36,TEAL)
	txt("TRANG BỊ",width-166,117,15)
	keycap("F1",width-209,38)
	txt("ĐIỀU KHIỂN",width-166,55,15)
	keycap("F2",width-209,69,30,GOLD)
	txt("TẮT BẮN TRẢ" if c.hostile else "BẬT BẮN TRẢ",width-166,86,15)
	status()
	crosshair(c)
	if g.hp<=0:
		box(0,0,width,height,Color("23181bcf"))
		txt("ĐÃ GỤC",cx,cy-36,48,RED,0.5)
		txt("ĐÃ HẠ %d BIA" % c.kills,cx,cy+10,19,PAPER,0.5)
		txt("ENTER    CHƠI LẠI",cx,cy+73,20,GOLD,0.5)


func drop_marker():
	var d=g.gear.drop
	if d.phase=="waiting": return
	var point=d.position+Vector3.UP*1.95
	var distance=roundi(d.position.distance_to(g.body.position))
	var screen=Vector2(cx,167)
	if not g.camera.is_position_behind(point):
		screen=g.camera.unproject_position(point)
		screen.x=clampf(screen.x,126,width-126)
		screen.y=clampf(screen.y,152,height-230)
	else:
		screen.x=width-130 if g.camera.to_local(point).x>0 else 130
	var title="TIẾP TẾ   %d m" % distance
	if d.phase=="falling": title="THẢ DÙ   ·   %d s" % ceili(d.timer)
	if d.near(): title="HÒM   ·   TAB"
	panel(screen.x-77,screen.y-30,154,30,NIGHT)
	txt(title,screen.x,screen.y-9,14,GOLD,0.5)
	draw_colored_polygon(PackedVector2Array([screen+Vector2(-7,3),screen+Vector2(7,3),screen+Vector2(0,11)]),GOLD)

const TYPES=["optic","tip","rail","mag","stock"]
const SHORT={"optic":"Ngắm","tip":"Nòng","rail":"Ray","mag":"Nạp","stock":"Báng","head":"Mũ","body":"Giáp","pack":"Ba lô"}
const ABBR={"dot":"Đỏ","2x":"2×","4x":"4×","6x":"6×","brake":"Bù giật","silencer":"Giảm thanh","choke":"Choke","grip":"Tay cầm","laser":"Laser","large":"Mở rộng","fast":"Nạp nhanh","stock":"Ổn định"}
var buttons={}
var targets={}
var scrolls=[0,0]
var held=null
var origin=Vector2.ZERO
var cursor=Vector2.ZERO
var dragging=false
var focus=""
var regions=[]

func clear_drag():
	held=null
	dragging=false
	focus=""
	scrolls=[0,0]
	buttons.clear()
	targets.clear()

func hit_area(table,at):
	for id in table:
		if table[id].has_point(at): return id
	return null

func can_discard(id):
	return id in g.gear.bag or id in g.gear.RESERVES

func drop_zone(at):
	return not inventory_bounds.has_point(at) or targets.ground.has_point(at) or targets.discard.has_point(at)

func inventory_input(event):
	cursor=event.position
	var k=g.gear
	if event is InputEventMouseMotion:
		if (held is int or (held is String and held!="close")) and cursor.distance_to(origin)>6: dragging=true
		return
	var over=hit_area(buttons,cursor)
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		for i in regions.size():
			if regions[i].has_point(cursor):
				scrolls[i]+=2 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -2
		return
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		held=null
		dragging=false
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	if event.pressed:
		origin=cursor
		held=over
		dragging=false
		if over in k.ITEMS: focus=over
		return
	var source=held
	held=null
	var moved=dragging or origin.distance_to(cursor)>6
	dragging=false
	if source==null: return
	if moved:
		if source is int:
			if over in k.ITEMS and not k.wearable(over) and k.ITEMS[over][1]!="supply": k.attach(over,source)
			else: k.message="Thả súng lên một phụ kiện."
			return
		if can_discard(source) and drop_zone(cursor):
			if k.discard(source): scrolls[0]=0
			return
		var where=hit_area(targets,cursor)
		if source in k.stacks:
			if where is String and where=="bag": k.pickup_one(source)
			return
		if source not in k.ITEMS: return
		if where is int:
			if k.ITEMS[source][1]=="supply": k.message="Cất gói vào ba lô rồi bấm vào gói để mở."
			elif k.wearable(source): k.message="Hãy thả vào ô bảo hộ."
			else: k.attach(source,where)
		elif where=="wear":
			if k.wearable(source): k.attach(source,k.selected)
			else: k.message="Đây là vị trí mũ, giáp và ba lô."
		elif where=="bag":
			if k.owner(source)>=0: k.detach(source)
			elif source not in k.bag: k.pickup_one(source)
		return
	if typeof(source)!=typeof(over) or source!=over: return
	if source is int:
		k.selected=source
		k.message="Đã chọn "+g.NAMES[source]+" để lắp phụ kiện."
	elif source=="close": k.toggle()
	elif source in k.bag:
		if k.owner(source)>=0: k.detach(source)
		else: k.use_item(source)
	elif source in k.nearby(): k.pickup_one(source)

func area(id,rect,tint):
	buttons[id]=rect
	draw_rect(rect,tint.lightened(0.1) if rect.has_point(cursor) else tint)

func icon(kind,x,y,col):
	var p=Vector2(x,y)
	match kind:
		"head":
			draw_arc(p,8,PI,TAU,12,col,5,true)
			box(x-10,y,22,3,col)
			box(x-10,y+2,5,5,col)
		"pack":
			box(x-8,y-8,16,17,col)
			box(x-4,y-11,8,3,col)
			box(x-5,y+1,10,5,INK)
			box(x-11,y,2,8,col)
			box(x+9,y,2,8,col)
		"body":
			box(x-8,y-5,16,15,col)
			for d in [-7,3]: box(x+d,y-10,4,6,col)
			for a in [0,4]: box(x-5,y+a,10,2,INK)
		"optic":
			draw_arc(p,8,0,TAU,24,col,2,true)
			for d in 4:
				var v=Vector2.from_angle(d*PI/2)
				draw_line(p+v*5,p+v*11,col,2)
			draw_circle(p,1.8,col)
		"mag":
			box(x-6,y-9,12,19,col)
			for a in [-5,0,5]: box(x-4,y+a,8,2,INK)
		"rail":
			box(x-9,y-7,18,5,col)
			draw_line(p,p+Vector2(-3,10),col,6)
		"stock":
			box(x-9,y-5,18,8,col)
			box(x-10,y-7,4,15,col)
		"supply":
			box(x-9,y-3,18,6,col)
			box(x-3,y-9,6,18,col)
		_:
			box(x-10,y-4,20,8,col)
			for a in [-6,-1,4]: box(x+a,y-4,2,8,INK)

const DARK_TEXT=Color("172938")
var inventory_bounds=Rect2()
var textures={}

func thumbnail(id,rect):
	var key=g.gear.models.current({"rounds":"ammo0","kits":"aid"}.get(id,id))
	draw_preview(key,rect)

func draw_preview(key,rect):
	if not textures.has(key):
		textures[key]=load("res://thumbs/"+key+".png")
	var tex: Texture2D=textures[key]
	var scale_factor=rect.size/tex.get_size()
	var dims=(tex.get_size()*minf(scale_factor.x,scale_factor.y)).round()
	var dest=Rect2((rect.get_center()-dims/2).round(),dims)
	draw_texture_rect(tex,Rect2(dest.position+Vector2(1,3),dims),false,Color("06111b38"))
	draw_texture_rect(tex,dest,false)

func stock_count(id):
	return g.gear.stock_count(id)

func bag_rows():
	var k=g.gear
	var rows=k.RESERVES.slice(0,3)+k.loose()+k.RESERVES.slice(3)
	return rows.filter(func(id): return id not in k.RESERVES or stock_count(id)>0)

func list_items(ids,idx,rect,count):
	var k=g.gear
	regions.append(rect)
	scrolls[idx]=clampi(scrolls[idx],0,maxi(0,ids.size()-count))
	var h=floor(rect.size.y/count)
	for j in mini(count,ids.size()):
		var id=ids[j+scrolls[idx]]
		var row=Rect2(rect.position+Vector2(0,j*h),Vector2(rect.size.x-6,h-3))
		var x=row.position.x
		var y=row.get_center().y
		var reserve=k.kind(id) in k.RESERVES
		var stack=reserve or id in ["aid","rounds"]
		var name_text=k.label(id).split(" ×")[0]
		var kind="DỰ TRỮ" if reserve else k.LABELS[k.ITEMS[id][1]]
		if id in k.stacks: kind="TRÊN ĐẤT"
		var valid=dragging and held is int and not reserve and not k.wearable(id) and k.fits(id,held)
		var highlighted=row.has_point(cursor) or (held is String and id==held)
		var bg=Color("ffd58b") if highlighted else (Color("aae7cf") if valid else Color("dce2e3"))
		area(id,row,bg)
		if id in k.RARE: box(x,row.position.y,5,row.size.y,GOLD)
		thumbnail(k.kind(id),Rect2(x+8,row.position.y+4,71,row.size.y-10))
		box(x+87,y-16,1,32,Color("13293632"))
		txt(name_text,x+100,y,16,DARK_TEXT)
		txt(kind,x+100,y+17,11,Color("4b626e"))
		if stack:
			txt("×%d" % stock_count(id),row.end.x-13,y+7,19,DARK_TEXT,1)
		else:
			txt("Tải %d" % k.weight(id),row.end.x-13,y+16,13,Color("485b63"),1)
			if id in k.PROTECT:
				txt("%d%%" % roundi(100.0*k.life[id]/k.ITEMS[id][4]),row.end.x-13,y-2,13,DARK_TEXT,1)
	if ids.size()>count:
		var unit=rect.size.y/ids.size()
		box(rect.end.x-4,rect.position.y,4,rect.size.y-3,Color("3a4e59"))
		box(rect.end.x-4,rect.position.y+unit*scrolls[idx],4,unit*count,GOLD)
	if ids.is_empty():
		var center=rect.get_center()
		txt("Không có đồ gần bạn" if idx==0 else "Ba lô trống",center.x,center.y-10,17,PAPER,0.5)
		txt("Tìm hòm sọc vàng hoặc hòm thả dù" if idx==0 else "Kéo đồ từ cột bên phải vào đây",center.x,center.y+17,14,LIGHT,0.5,false)

func gun_card(i,x,y):
	var k=g.gear
	var valid=dragging and held in k.ITEMS and k.fits(held,i) and not k.wearable(held) and not k.has(held,i)
	var pistol=i==2
	var r=Rect2(x,y,508,166 if pistol else 216)
	targets[i]=r
	var tone=TEAL if valid else (GOLD if i==k.selected else LIGHT)
	var head=Rect2(x,y,508,40)
	var image_area=Rect2(x,y+40,180 if pistol else 508,126 if pistol else 103)
	var active=head.has_point(cursor) or image_area.has_point(cursor)
	draw_rect(r,Color("1b2d39fa"))
	draw_rect(head,Color("30544e") if valid else (Color("38505e") if active else Color("283d4d")))
	keycap(str(i+1),x+12,y+9,28,tone)
	txt(g.NAMES[i],x+52,y+27,18,PAPER)
	txt("SÚNG LỤC" if pistol else "SÚNG CHÍNH %d" % (i+1),x+169,y+26,12,tone)
	txt("ĐẠN",x+385,y+26,12,LIGHT,1)
	txt("%d / %d" % [g.ammo[i],g.reserve[i]],x+493,y+27,18,tone,1)
	draw_rect(image_area,Color("3d5564") if active else Color("344958"))
	thumbnail("gun"+str(i),image_area.grow(-3 if not pistol else -10))
	for j in (4 if pistol else 5):
		var field=TYPES[j]
		var id=k.mounts[i].get(field,"")
		var key=Rect2(x+14+j*98,y+148,88,60)
		if pistol: key=Rect2(x+193+j*78,y+68,71,69)
		var fits=valid and k.ITEMS[held][1]==field
		var mid=key.get_center()
		if id!="":
			area(id,key,Color("b8cdce"))
			thumbnail(id,Rect2(key.position+Vector2(4,2),key.size-Vector2(8,21)))
			txt(ABBR[id],mid.x,key.end.y-5,11,DARK_TEXT,0.5)
		else:
			draw_rect(key,Color("214a46") if fits else Color("14242f"))
			icon(field,mid.x,mid.y-8,TEAL if fits else Color("748996"))
			txt(SHORT[field],mid.x,key.end.y-7,13,TEAL if fits else LIGHT,0.5)
		draw_rect(key,TEAL if fits else Color("617784"),false,2 if fits else 1)
	# Mounted items receive clicks before the underlying gun.
	buttons[i]=r
	if valid or i==k.selected:
		draw_rect(r,tone,false,2)
		box(x,y,4,r.size.y,tone)

func worn_cells(x,y):
	var k=g.gear
	targets["wear"]=Rect2(x,y,88,318)
	for i in 3:
		var field=["head","body","pack"][i]
		var item=k.armor.get(field,"")
		var cell=Rect2(x,y+i*109,88,100)
		var c=cell.get_center()
		if item=="":
			draw_rect(cell,Color("152634eb"))
			icon(field,c.x,c.y,Color("849ba7"))
		else:
			area(item,cell,Color("344958"))
			thumbnail(item,Rect2(cell.position+Vector2(3,21),Vector2(82,56)))
		var fits=dragging and held in k.ITEMS and k.ITEMS[held][1]==field
		draw_rect(cell,TEAL if fits else Color("516977"),false,2 if fits else 1)
		txt(SHORT[field].to_upper(),c.x,c.y-32,12,PAPER,0.5)
		txt("Trống" if item=="" else ("Cấp "+item.right(1) if field=="pack" else "%d ĐB" % k.life[item]),c.x,c.y+42,13,LIGHT if item=="" else TEAL,0.5)

func comparison(id,x,y):
	var k=g.gear
	var sel=k.selected
	if dragging:
		var destination=hit_area(targets,cursor)
		if destination is int: sel=destination
		if held is int: sel=held
	var data=k.ITEMS[id]
	var field=data[1]
	var current=(k.armor if k.wearable(id) else k.mounts[sel]).get(field,"")
	if current==id: current=""
	var ok=k.fits(id,sel) or field=="supply"
	var baseline=k.ITEMS[current][0] if current!="" else "Mặc định"
	txt(data[0],x+14,y+27,18,GOLD if id in k.RARE else PAPER)
	txt("Tải %d" % k.weight(id),x+326,y+27,14,LIGHT,1)
	txt(data[3],x+14,y+49,14,LIGHT,0,false)
	if not ok:
		txt("Không phù hợp với "+g.NAMES[sel],x+14,y+89,15,RED)
		var supported=[]
		for i in 3:
			if k.fits(id,i): supported.append(g.NAMES[i])
		txt("Dùng cho   "+", ".join(supported),x+14,y+119,14,PAPER)
		return
	if field=="supply":
		txt("Bấm vào gói trong ba lô để thêm vào dự trữ.",x+14,y+99,14,PAPER,0,false)
		return
	txt("SO VỚI   "+baseline,x+14,y+75,13,GOLD)
	if not k.wearable(id): txt(g.NAMES[sel],x+326,y+75,13,LIGHT,1)
	var rows=k.compare(id,current,sel)
	for i in rows.size():
		var row=rows[i]
		var top=y+86+30*i
		var diff=(row[2]-row[1])*row[4]
		box(x+14,top,314,1,Color("415460"))
		txt(row[0],x+14,top+21,13,PAPER,0,false)
		txt(str(row[1])+row[3],x+221,top+21,14,LIGHT,1)
		var change="▲ " if diff>0 else ("▼ " if diff<0 else "")
		txt(change+str(row[2])+row[3],x+326,top+21,14,TEAL if diff>0 else (RED if diff<0 else PAPER),1)

func weapon_stats(weapon,x,y):
	var k=g.gear
	var equipped=g.slot if g.slot<3 else g.last_gun
	var values=[]
	for i in [equipped,weapon]:
		var reload_time=[1.75,2.2,1.51][i]*(0.7 if k.has("fast",i) else 1.0)
		var speed=g.combat.SPEED[i]
		var recoil=[17,76,42][i]*(0.72 if k.has("brake",i) else 1.0)*(0.78 if k.has("grip",i) else 1.0)
		values.append([k.capacity(i),snappedf(reload_time,0.01),speed,snappedf(500*pow(25.0/speed,2),0.1),snappedf(recoil,0.1)])
	txt("THÔNG SỐ",x+14,y+27,14,GOLD)
	txt(g.NAMES[equipped],x+227,y+27,12,LIGHT,1)
	txt(g.NAMES[weapon],x+326,y+27,12,TEAL,1)
	for i in 5:
		var top=y+39+i*28
		var diff=(values[1][i]-values[0][i])*(1 if i in [0,2] else -1)
		box(x+14,top,314,1,Color("415460"))
		txt(["Sức chứa (viên)","Thay đạn (s)","Tốc độ đạn (m/s)","Độ rơi ở 25 m (cm)","Giật dọc (mrad)"][i],x+14,top+20,13,PAPER,0,false)
		txt(values[0][i],x+227,top+20,14,LIGHT,1)
		txt(values[1][i],x+326,top+20,14,TEAL if diff>0 else (RED if diff<0 else PAPER),1)

func reserve_info(id,x,y):
	var k=g.gear
	var index=k.RESERVES.find(k.kind(id))
	txt(k.label(id),x+14,y+30,18,PAPER)
	txt("×%d" % stock_count(id),x+326,y+30,19,GOLD,1)
	thumbnail(k.kind(id),Rect2(x+12,y+54,106,88))
	if id in k.stacks:
		txt("TRÊN ĐẤT",x+138,y+74,13,TEAL)
		txt("Bấm để nhặt chồng này",x+138,y+100,14,LIGHT,0,false)
		return
	txt("DỰ TRỮ",x+138,y+74,13,TEAL)
	txt("Không tính vào tải ba lô",x+138,y+98,14,LIGHT,0,false)
	if index<3:
		txt("Trong súng   %d / %d" % [g.ammo[index],g.gear.capacity(index)],x+138,y+124,15,PAPER)
	else:
		txt("Dùng khi chiến đấu",x+138,y+124,14,PAPER)

func inventory():
	var k=g.gear
	var x=round(cx-653)
	var y=round(cy-361)
	var nearby=k.nearby()
	var bag=bag_rows()
	buttons.clear()
	targets.clear()
	regions.clear()
	box(0,0,width,height,Color("09162482"))
	panel(x,y,1306,52,Color("101f29f7"))
	draw_texture_rect(logo,Rect2(x+12,y+5,42,42),false)
	txt("KHO ĐỒ",x+66,y+35,23)
	txt("F3   MẪU 3D",x+1144,y+32,14,TEAL,1)
	var bx=x
	var nx=x+964
	var gy=y+62
	inventory_bounds=Rect2(x,y,1306,722)
	targets["bag"]=Rect2(bx,gy,334,618)
	targets["ground"]=Rect2(nx,gy,342,424)
	targets["discard"]=Rect2(x+346,gy+329,88,289)
	var dropping=dragging and can_discard(held)
	var discard_now=dropping and drop_zone(cursor)
	var hint=k.message
	if dragging:
		if held is int: hint="Thả súng lên một phụ kiện tương thích."
		elif held in k.stacks: hint="Thả chồng đồ vào ba lô để nhặt."
		elif discard_now: hint="Thả chuột để vứt xuống đất. Chuột phải để hủy."
		elif held in k.RESERVES: hint="Kéo ra ngoài viền đỏ để vứt cả chồng."
		elif k.wearable(held): hint="Thả vào ô trang bị hoặc ba lô."
		elif k.ITEMS[held][1]=="supply": hint="Thả vào ba lô. Bấm vào gói trong ba lô để mở."
		else: hint="Thả lên súng có ô sáng xanh để lắp phụ kiện."
	txt(hint,x+205,y+33,16,LIGHT,0,false)
	area("close",Rect2(x+1174,y+9,120,34),GOLD)
	txt("TAB   ĐÓNG",x+1234,y+32,14,INK,0.5)
	draw_rect(targets.bag,Color("111e29f7"))
	draw_rect(targets.ground,Color("111e29ed"))
	txt("BA LÔ",bx+12,gy+29,18,GOLD)
	txt("%d / %d" % [k.used(),k.limit_space()],bx+321,gy+29,17,TEAL,1)
	box(bx+12,gy+38,310,4,Color("344852"))
	box(bx+12,gy+38,310.0*k.used()/k.limit_space(),4,TEAL)
	txt("GẦN ĐÂY   ·   %d" % nearby.size(),nx+12,gy+28,17,GOLD)
	if not nearby.is_empty(): txt("F   NHẶT 1 MÓN",nx+329,gy+27,12,LIGHT,1)
	list_items(nearby,0,Rect2(nx+5,gy+43,334,378),6)
	list_items(bag,1,Rect2(bx+5,gy+50,326,565),10)
	worn_cells(x+346,gy)
	for i in 3: gun_card(i,x+444,gy+i*226)
	var over=hit_area(buttons,cursor)
	if held in k.ITEMS: focus=held
	elif over in k.ITEMS: focus=over
	if focus not in k.bag and focus not in nearby: focus=(nearby+k.loose()+[""])[0]
	var info_y=gy+433
	box(nx,info_y,342,185,Color("192b37fc"))
	if dragging and k.kind(held) in k.RESERVES: reserve_info(held,nx,info_y)
	elif dragging and held is int and over in k.ITEMS: comparison(over,nx,info_y)
	elif not dragging and over is int: weapon_stats(over,nx,info_y)
	elif not dragging and k.kind(over) in k.RESERVES: reserve_info(over,nx,info_y)
	elif focus=="": weapon_stats(k.selected,nx,info_y)
	elif focus in k.stacks: reserve_info(focus,nx,info_y)
	else: comparison(focus,nx,info_y)
	box(x,y+688,1306,34,Color("101f29ee"))
	txt("1 / 2 / 3    Chọn súng        •        Bấm để nhặt, lắp hoặc tháo        •        Kéo ra ngoài để vứt        •        Chuột phải hủy kéo        •        Lăn chuột để cuộn",x+653,y+711,15,LIGHT,0.5,false)
	if dropping:
		var zone=targets.discard
		var mid=zone.get_center()
		draw_rect(zone,Color("872d22eb") if zone.has_point(cursor) else Color("401e1be8"))
		draw_rect(zone,RED,false,2)
		draw_rect(targets.ground,RED,false,2)
		draw_rect(inventory_bounds.grow(4),RED,false,3)
		box(mid.x-14,mid.y-28,28,3,PAPER)
		box(mid.x-5,mid.y-32,10,3,PAPER)
		draw_rect(Rect2(mid.x-10,mid.y-22,20,20),PAPER,false,2)
		for i in [-4,3]: box(mid.x+i,mid.y-18,2,12,PAPER)
		txt("VỨT ĐỒ",mid.x,mid.y+24,14,PAPER,0.5)
	if dragging:
		var title=g.NAMES[held] if held is int else k.label(held)
		if k.kind(held) in k.RESERVES: title+=" ×%d" % stock_count(held)
		var p=Vector2(clampf(cursor.x+15,0,width-242),clampf(cursor.y+14,0,height-56))
		panel(p.x,p.y,240,54,RED if discard_now else GOLD)
		thumbnail("gun"+str(held) if held is int else k.kind(held),Rect2(p.x+6,p.y+4,63,43))
		txt(title,p.x+76,p.y+33,14,DARK_TEXT)

const PER_PAGE=15
var gallery_open=false
var page=0
var entries=[]
var cards={}

func open_gallery():
	clear_drag()
	if entries.is_empty():
		for id in g.gear.models.VARIANTS:
			for i in g.gear.models.VARIANTS[id].size(): entries.append([id,i])
	gallery_open=true
	g.pause_game(true)

func close_gallery():
	gallery_open=false
	if not g.gear.open: g.pause_game(false)
	queue_redraw()

func gallery_input(event):
	var step=0
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_F3,KEY_TAB: close_gallery()
			KEY_LEFT: step=-1
			KEY_RIGHT: step=1
	elif event is InputEventMouseMotion:
		cursor=event.position
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_DOWN: step=1
			MOUSE_BUTTON_WHEEL_UP: step=-1
			MOUSE_BUTTON_LEFT:
				var hit=hit_area(cards,event.position)
				if hit is int:
					var pair=entries[hit]
					g.gear.change_model(pair[0],pair[1])
				elif hit=="close": close_gallery()
				elif hit=="prev": step=-1
				elif hit=="next": step=1
	if step!=0:
		page=posmod(page+step,ceili(float(entries.size())/PER_PAGE))
		cards.clear()
	queue_redraw()

func gallery():
	var x=cx-616
	var y=cy-345
	var kit=g.gear.models
	cards.clear()
	box(0,0,width,height,Color("0b1824ac"))
	panel(x,y,1232,690,Color("101f29fc"))
	box(x+24,y+20,5,45,GOLD)
	txt("MẪU 3D   /   SÂN TẬP",x+45,y+40,23)
	txt("Bấm để đổi ngoại hình. Chỉ số, loại đạn và hiệu ứng vẫn theo ô trang bị.",x+45,y+64,16,LIGHT,0,false)
	cards.close=Rect2(x+1062,y+22,146,42)
	draw_rect(cards.close,TEAL if cards.close.has_point(cursor) else GOLD)
	txt("F3    ĐÓNG",x+1135,y+49,16,INK,0.5)
	for j in mini(PER_PAGE,entries.size()-page*PER_PAGE):
		var k=page*PER_PAGE+j
		var id=entries[k][0]
		var index=entries[k][1]
		var active=kit.choices.get(id,0)==index
		var pos=Vector2(x+24+(j%5)*239,y+88+floori(j/5.0)*173)
		var r=Rect2(pos,Vector2(228,162))
		cards[k]=r
		var hover=r.has_point(cursor)
		var color=TEAL if active else GOLD if hover else LIGHT
		draw_rect(r,Color("2b4a49") if active else Color("253949"))
		draw_rect(Rect2(pos+Vector2(6,33),Vector2(216,94)),Color("e6e7dc") if hover else Color("bccdcd"))
		draw_preview(kit.key(id,index),Rect2(pos+Vector2(10,37),Vector2(208,86)))
		var slot=kit.HELD.find(id)
		var label=g.NAMES[slot] if slot>=0 else g.gear.ITEMS[id][0].to_upper()
		txt(label,pos.x+10,pos.y+23,13,color)
		if active: txt("✓",pos.x+216,pos.y+23,16,TEAL,1)
		var title=kit.title(id,index) if kit.VARIANTS[id].size()>1 else label.capitalize()
		txt(title,pos.x+114,pos.y+151,14,PAPER,0.5)
		if active or hover: draw_rect(r,color,false,2)
	txt("Lăn chuột hoặc dùng phím ← → để chuyển trang",x+24,y+651,16,LIGHT,0,false)
	txt("TRANG   %d / %d" % [page+1,ceili(float(entries.size())/PER_PAGE)],x+1050,y+652,16,PAPER,0.5)
	cards.prev=Rect2(x+899,y+625,78,40)
	cards.next=Rect2(x+1130,y+625,78,40)
	for id in ["prev","next"]:
		draw_rect(cards[id],GOLD if cards[id].has_point(cursor) else LIGHT)
		txt("←" if id=="prev" else "→",cards[id].get_center().x,y+652,22,INK,0.5)



