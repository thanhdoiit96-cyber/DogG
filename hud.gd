extends Control
var g
const INK=Color("101e28ed")
const NIGHT=Color("111b25cf")
const PAPER=Color("fff5dd")
const GOLD=Color("ffc054")
const LIGHT=Color("c4cfd1")
const TEAL=Color("67e6bf")
const RED=Color("ff6748")
const logo=preload("res://brand/dogg.svg")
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

func sight_picture(center):
	var optic=g.gear.mounts[g.slot].get("optic","")
	if optic in ["2x","4x","6x"]:
		var radius=height*0.36
		var shade=Color("030910bc")
		var outer=Vector2(width,height).length()
		draw_arc(center,(radius+outer)*0.5,0,TAU,160,shade,outer-radius,true)
		draw_arc(center,radius,0,TAU,160,Color("0a1117"),22,true)
		draw_arc(center,radius-9,0,TAU,160,Color("586772"),2,true)
		draw_arc(center,radius+12,0,TAU,160,Color("33434d"),5,true)
		var ticks={"2x":3,"4x":5,"6x":8}[optic]
		for i in 4:
			var d=Vector2.from_angle(i*PI/2)
			draw_line(center+d*7,center+d*radius,INK,1.6,true)
			draw_line(center+d*radius*0.68,center+d*radius,INK,5,true)
			for j in range(1,ticks+1):
				var at=center+d*j*radius*0.64/(ticks+1)
				var size=6 if j%2==0 else 3
				draw_line(at+d.orthogonal()*size,at-d.orthogonal()*size,INK,2)
		draw_circle(center,2.5,RED)
		txt(optic.to_upper(),cx+radius*0.59,cy+radius*0.45,13,PAPER,0,false,true)
	elif optic=="dot":
		var holo=g.gear.models.choices.get("dot",0)==1
		if holo:
			draw_rect(Rect2(center-Vector2(129,96),Vector2(258,192)),INK,false,13)
			draw_arc(center,18,0,TAU,56,RED,2,true)
		else:
			draw_arc(center,117,0,TAU,96,INK,14,true)
			draw_arc(center,110,0,TAU,96,Color("627478"),2,true)
		draw_circle(center,5.5,Color("ff38064d"))
		draw_circle(center,2.9,Color("ff2717"))
	else:
		draw_arc(center,43,0.18,PI-0.18,48,INK,6,true)
		draw_line(center+Vector2(0,6),center+Vector2(0,44),INK,5)
		draw_circle(center,2.5,GOLD)

func crosshair(c):
	if g.primed:
		var hot=g.pin_out
		var time_left=g.FUSE-g.cooking
		var color=RED if hot and time_left<1.0 else GOLD
		panel(cx-137,88,274,46)
		var msg="R   RÚT CHỐT   ·   THẢ ĐỂ NÉM" if g.slot==3 else "THẢ ĐỂ NÉM KHÓI"
		if hot: msg="ĐÃ RÚT CHỐT   ·   %.1f s" % time_left
		txt(msg,cx,115,15,color,0.5)
		if hot: box(cx-126,125,252*time_left/g.FUSE,4,color)
	if Input.is_key_pressed(KEY_ALT) or g.task in ["vault","switch"]: return
	var center=Vector2(cx,cy)
	if g.slot<3 and g.sight_blend>0.78:
		sight_picture(center)
	else:
		var gap=5+g.spread()*580+(8 if g.gear.family(g.slot)==g.Weapons.SHOTGUN else 0)
		if g.slot<3 and g.task=="":
			for i in 4:
				var d=Vector2.from_angle(i*PI/2)
				var a=center+d*gap
				var b=a+d*(5 if g.ads>0.8 else 10)
				draw_line(a,b,INK,4.1,true)
				draw_line(a,b,PAPER,2,true)
		draw_circle(center,3,INK)
		draw_circle(center,1.9,RED if g.gear.has("laser",g.slot) else Color.WHITE)
	if c.hit_timer>0:
		for i in 4:
			var d=Vector2.from_angle(i*PI/2+PI/4)
			draw_line(center+d*9,center+d*19,INK,5,true)
			draw_line(center+d*9,center+d*19,RED if c.lethal else PAPER,3,true)
		var marker=("HẠ BIA   " if c.lethal else "")+str(c.number)
		if c.last_zone!="": marker+="  ·  "+c.last_zone
		txt(marker,cx+28,cy-22+c.hit_timer*32,19,RED if c.lethal else PAPER,0,true,true)
	if c.player_flash>0:
		var red=Color(0.93,0.09,0.04,c.player_flash*0.44)
		box(0,0,width,height,red)
		draw_arc(center,91,c.direction-1.9,c.direction-1.24,24,RED,6,true)
	if g.ads>0.8:
		var info=cx+height*0.43 if g.sighted else cx
		txt("%d m" % roundi(g.camera.position.distance_to(g.range_point)),info,cy+53,14,PAPER,0.5,true,true)
		if not g.moving: txt("NÍN THỞ" if g.steady else "SHIFT   NÍN THỞ",info,cy+83,13,GOLD if g.steady else PAPER,0.5,true,true)

func weapon_icon(x,y,slot):
	box(x-8,y-6,125,42,Color("b7c5c7"))
	var key=g.gear.guns[slot] if slot<3 else g.gear.models.current(g.gear.models.HELD[slot])
	draw_preview(key,Rect2(x-4,y-4,117,38))

func status(rescue_available=false):
	var y=height-115
	panel(30,y,278,86)
	var state=["ĐỨNG","NGỒI THẤP","NẰM SẤP"][g.stance]
	if g.crawling: state="ĐANG BÒ"
	elif g.running: state="CHẠY NHANH"
	elif g.stance==1 and g.moving: state="ĐI KHOM"
	txt(state,48,y+26,14,PAPER)
	var hp_color=RED if g.net.down or g.hp<=30 else TEAL
	txt("SỨC BỀN" if g.net.down else "HP",246,y+26,13,LIGHT,1)
	txt(g.hp,289,y+27,21,hp_color,1)
	box(48,y+37,242,11,Color("49525b"))
	box(48,y+37,g.hp*2.42,11,hp_color)
	box(48,y+54,242,4,Color("49525b"))
	box(48,y+54,g.stamina*2.42,4,GOLD)
	txt("CHỜ ĐỒNG ĐỘI" if g.net.down else "H    CỨU THƯƠNG   ×%d" % g.kits,48,y+76,13,LIGHT)
	txt("F1   MENU" if g.online else "F5   ĐẶT LẠI",289,y+76,13,LIGHT,1)
	var x=width-332
	panel(x,y,302,86)
	keycap(str(g.slot+1),x+14,y+13,24,GOLD)
	txt(g.profile(g.slot).name if g.slot<3 else g.NAMES[g.slot] if g.slot!=5 else g.gear.models.title("melee",g.gear.models.choices.get("melee",0)).to_upper(),x+47,y+30,17)
	weapon_icon(x+22,y+46,g.slot)
	if g.slot<3:
		txt("%02d" % g.ammo[g.slot],x+225,y+49,43,GOLD if g.ammo[g.slot]>0 else RED,1)
		txt("/ %d" % g.stock(g.slot),x+235,y+47,17,LIGHT)
		var p=g.profile(g.slot)
		var firing=g.MODES[g.gear.fire_modes[g.slot]] if p.automatic else "TỪNG VIÊN"
		txt(p.caliber+"  ·  "+firing,x+290,y+72,12,PAPER,1)
	elif g.slot<5:
		txt("× %d" % g.reserve[g.slot],x+278,y+50,32,GOLD,1)
	else: txt("CẬN CHIẾN",x+282,y+51,16,GOLD,1)
	if g.task in ["reload","heal","drink"]:
		panel(cx-105,cy+75,210,44)
		txt({"reload":"THAY ĐẠN","heal":"HỒI MÁU","drink":"UỐNG TĂNG LỰC"}[g.task],cx,cy+100,15,PAPER,0.5)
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
	var nearby=g.gear.nearby(false)
	var boxes=g.gear.nearby_boxes()
	if not boxes.is_empty() and g.ads<0.1:
		msg="F   MỞ HÒM   /   "+g.gear.crates[boxes.front()].tag
	elif not nearby.is_empty() and g.ads<0.1 and not g.moving:
		msg="F   "+g.gear.label(nearby.front())+"     ·     TAB   KHO"
	panel(30,y-76,170,31,NIGHT)
	txt("BA LÔ    %d / %d" % [g.gear.used(),g.gear.limit_space()],48,y-55,14,TEAL)
	panel(30,y-112,278,31,NIGHT)
	txt("Y    TĂNG LỰC    ×%d" % g.drinks,48,y-91,14,LIGHT)
	if g.boost>0: txt("+18%%   %ds" % ceili(g.boost),291,y-91,14,GOLD,1)
	var c=g.combat
	if c.noise_time>0 or c.detected_time>0:
		panel(30,y-148,278,31,NIGHT)
		txt(("%s  ~%d m" % [c.noise_name,roundi(c.noise_radius)]) if c.noise_time>0 else "YÊN TĨNH",48,y-127,13,PAPER)
		if c.detected_time>0: txt("BỊ NGHE THẤY",294,y-127,12,GOLD,1)
	drop_marker()
	if nearby.is_empty() and g.near_supply(): msg="F    TIẾP TẾ ĐẠN VÀ THUỐC"
	if boxes.is_empty() and g.slot<3 and g.ammo[g.slot]==0 and g.task=="": msg="R    THAY ĐẠN"
	if g.note_time>0: msg=g.note
	if g.primed or g.net.down or g.net.rescue_peer!="" or rescue_available: msg=""
	if msg!="":
		panel(cx-152,height-99,304,39)
		txt(msg,cx,height-73,15,GOLD,0.5)

func menu():
	box(0,0,width,height,Color("0b1725ac"))
	var x=cx-476
	var y=cy-290
	panel(x,y,952,580,Color("12212bfa"))
	box(x+27,y+27,6,45,GOLD)
	txt("DogG    /    ĐIỀU KHIỂN",x+50,y+60,28)
	txt("KHE GIÓ" if g.survival else "SÂN TẬP    01",x+916,y+57,15,GOLD,1)
	var lists=[
		[["W A S D","Di chuyển"],["Shift / Ctrl","Chạy nhanh / đi chậm"],["C / Z","Ngồi / nằm · WASD để bò"],["Space","Nhảy hoặc vượt thùng thấp"],["Q / E","Nghiêng trái / phải"],["Alt","Giữ để nhìn quanh"],["V / T","Đổi góc nhìn / đổi vai"],["=","Tự động chạy"],["F","Tiếp tế ở thùng dấu cộng"],["H / Y","Hồi máu / uống tăng lực"]],
		[["Chuột trái","Bắn / giữ rồi thả để ném"],["Chuột phải","Giữ ngắm vai / bấm dùng kính"],["1 / 2 / 3","Hai súng chính / súng lục"],["4 / 5 / G","Lựu đạn nổ / khói / đổi loại"],["6 / X","Rút / cất vũ khí cận chiến"],["M / giữa","Đánh nhanh"],["R / B","Nạp hoặc rút chốt / chế độ bắn"],["F2","Bật hoặc tắt bia bắn trả"],["F5","Đặt lại sân tập"],["Esc / F1","Tạm dừng / tiếp tục"]]]
	if g.survival:
		lists[0][8]=["F / Tab","Nhặt một món / mở kho"]
		lists[1][5]=["M / giữa","Bản đồ / đánh nhanh"]
		lists[1][7]=["F6","Đổi sang sân tập"]
		lists[1][8]=["F5","Ván mới, đổi điểm xuất phát"]
		if g.online:
			lists[1][7]=["Giữ F","Cứu đồng đội trong 6 giây"]
			lists[1][8]=["L","Mở / đóng nhật ký hạ gục"]
			lists[1][9]=["Esc / F1","Đóng bảng điều khiển"]
	else: lists[0][7]=["= / F6","Chạy tự động / đến Khe Gió"]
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
	txt("O    CÀI ĐẶT",x+476,y+542,15,TEAL,0.5)
	txt("X    VỀ SẢNH",x+914,y+542,15,LIGHT,1)

func draw_entry():
	var f=g.flight
	g.zone.draw(self)
	if g.zone.expanded: return
	panel(30,26,264,64)
	draw_texture_rect(logo,Rect2(39,34,48,48),false)
	txt("KHE GIÓ   /   ĐỘI %d" % (g.net.side+1),99,65,18)
	if f.phase=="waiting":
		panel(cx-205,31,410,102)
		txt("SẢNH CHỜ    /    LÊN MÁY BAY SAU",cx,63,17,TEAL,0.5)
		txt("%02d GIÂY" % ceili(f.wait_left),cx,109,35,GOLD,0.5)
		box(cx-185,120,370*f.wait_left/15.0,3,TEAL)
		panel(30,101,264,211,NIGHT)
		txt("ĐỘI CỦA BẠN",48,133,15,TEAL)
		var row=0
		for m in f.roster:
			if int(m.side)!=g.net.side: continue
			draw_circle(Vector2(53,162+row*32),5,g.zone.team_color(m.spawn))
			txt(m.name+("   •   Bạn" if m.id==g.net.state.id else ""),69,168+row*32,16)
			row+=1
		txt("CÒN SỐNG    %d" % g.net.alive,48,291,15,GOLD)
		panel(cx-240,146,480,42,INK)
		txt("1 chảo    •    2 ô súng chính    •    1 ô súng lục    •    4 ô đồ",cx,173,16,PAPER,0.5)
	elif f.phase=="plane":
		panel(cx-190,32,380,98)
		txt("KHE GIÓ     /     ĐANG BAY",cx,61,16,TEAL,0.5)
		txt("Tự nhảy sau %d giây" % ceili(maxf(0,f.duration-f.elapsed)),cx,94,23,GOLD,0.5)
		txt("TRÊN MÁY BAY    %d" % f.roster.size(),cx,116,15,PAPER,0.5)
	else:
		panel(cx-141,34,282,59)
		txt("ĐỘ CAO     %d m" % roundi(f.height),cx,72,24,GOLD,0.5)
	if f.phase!="waiting":
		panel(30,98,264,39,NIGHT)
		txt("CÒN SỐNG    %d" % g.net.alive,48,124,17,TEAL)
		draw_squad(143)
	panel(cx-314,height-98,628,54,INK)
	var action={"waiting":"WASD   Di chuyển","plane":"SPACE   Nhảy dù","chute":"WASD   Lái dù"}[f.phase]
	txt(action,cx-282,height-65,18,GOLD)
	txt("M   Mở bản đồ và đánh dấu điểm đáp",cx+278,height-65,17,PAPER,1)

func crate_labels():
	for box_data in g.gear.crates.values():
		var at=box_data.node.position+Vector3.UP*0.87
		var dist=g.body.position.distance_to(at)
		if dist>18 or g.camera.is_position_behind(at): continue
		if not g.combat.ray(g.camera.position,at,1).is_empty(): continue
		var p=g.camera.unproject_position(at)
		var label="HÒM   /   "+box_data.tag
		txt(label,p.x,p.y,15,GOLD,0.5,true,true)
		txt("F   Mở hòm" if g.gear.near_box(box_data) else "%d m" % roundi(dist),p.x,p.y+21,14,PAPER,0.5,true,true)

func match_report():
	var net=g.net
	box(0,0,width,height,Color("06121dc9"))
	var x=cx-425
	var y=cy-264
	var accent=GOLD if net.won else RED
	panel(x,y,850,528,Color("0e202df7"))
	box(x,y+30,6,90,accent)
	txt("DogG     /     KHE GIÓ     •     ĐỘI %d" % (net.side+1),x+38,y+54,16,TEAL)
	txt(net.result,x+35,y+111,46,accent)
	draw_texture_rect(logo,Rect2(x+706,y+23,101,101),false)
	if net.seconds:
		txt("THỜI LƯỢNG     %02d:%02d" % [net.seconds/60,net.seconds%60],x+810,y+154,15,LIGHT,1)
	var reward="CUSTOM    /    KHÔNG TÍNH THƯỞNG" if net.custom else ("ĐẤU THƯỜNG    /    +%d XP" % net.xp if net.state.get("profile")!=null else "ĐẤU THƯỜNG    /    KHÁCH")
	txt(reward,x+39,y+154,15,LIGHT)
	for i in 3:
		var sx=x+38+i*263
		panel(sx,y+172,247,71,Color("223b47"))
		txt(["HẠ GỤC","HỖ TRỢ","SÁT THƯƠNG"][i],sx+16,y+214,15,LIGHT)
		txt([net.kills,net.assists,net.damage][i],sx+225,y+220,32,accent,1)
	txt("THÀNH VIÊN",x+41,y+284,14,TEAL)
	for i in 3: txt(["HẠ","HỖ TRỢ","SÁT THƯƠNG"][i],x+501+i*150,y+284,14,TEAL,1)
	var row=0
	for member in net.scores:
		if int(member.side)!=net.side: continue
		var sy=y+300+row*43
		box(x+39,sy,771,1,Color("ffffff22"))
		var mine=member.id==net.state.get("id","")
		txt(member.name+("    •    Bạn" if mine else ""),x+42,sy+28,17,GOLD if mine else PAPER)
		for i in 3: txt(int([member.kills,member.assists,member.damage][i]),x+501+i*150,sy+28,17,PAPER,1)
		row+=1
	keycap("ENTER",x+39,y+465,76,GOLD)
	txt("VỀ SẢNH",x+130,y+483,17)
	if net.socket: txt("GIỮ ĐỘI    /    "+net.state.team,x+805,y+483,16,TEAL,1)

func teammate_distance(peer):
	var at=g.flight.plane.position if peer.phase=="plane" else peer.position
	return "%d m" % roundi(g.body.position.distance_to(at))

func draw_squad(y):
	for member in g.flight.roster:
		var peer=g.net.peers.get(member.id)
		if not peer or not peer.friend or not peer.received: continue
		var tint=g.zone.team_color(member.spawn)
		panel(30,y,237,43,NIGHT)
		draw_circle(Vector2(46,y+17),5,tint,true,-1,true)
		draw_string(bold,Vector2(59,y+22),peer.tag,HORIZONTAL_ALIGNMENT_LEFT,127,14,PAPER)
		txt(teammate_distance(peer),253,y+22,14,tint,1)
		box(44,y+31,209,4,INK)
		box(44,y+31,209*clampf(peer.hp/100.0,0,1),4,RED if peer.down else tint)
		if peer.down: txt("+",186,y+23,20,RED,0.5)
		y+=46

func combat_log():
	var net=g.net
	panel(30,205,237,36,NIGHT)
	txt("HẠ   %02d" % net.kills,45,229,16,GOLD)
	txt("HỖ TRỢ   %02d" % net.assists,250,229,16,TEAL,1)
	draw_squad(245)
	draw_feed()

func draw_feed():
	var net=g.net
	var rows=net.feed_rows()
	if not net.feed_open and rows.is_empty(): return
	var edge=width-26
	var y=306
	if net.feed_open:
		panel(edge-396,y,396,30,INK)
		txt("L   Thu gọn     •     PgUp / PgDn     %d / %d" % [net.feed_page+1,net.feed_pages()],edge-12,y+20,14,TEAL,1)
		y+=33
		if rows.is_empty():
			txt("Chưa có lượt hạ gục",edge-8,y+18,14,PAPER,1,true,true)
	for row in rows:
		var msg=(row.by+"   ›   " if row.by!="" else "")+row.target+"    ·    "+row.reason
		var pt=14 if net.feed_open else 13
		while pt>10 and bold.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>376: pt-=1
		var w=mini(396,ceili(bold.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x)+20)
		panel(edge-w,y,w,22,INK if net.feed_open else NIGHT)
		draw_string(bold,Vector2(edge-w+10,y+16),msg,HORIZONTAL_ALIGNMENT_LEFT,w-18,pt,GOLD if row.mine else PAPER)
		y+=24
	if not net.feed_open and net.feed.size()>net.FEED_RECENT:
		panel(edge-208,y,208,22,NIGHT)
		txt("L    Xem thêm   •   %d lượt" % net.feed.size(),edge-10,y+16,13,TEAL,1)

func draw_rescue(mate):
	var net=g.net
	var now=Time.get_ticks_msec()
	var y=height-168
	if net.down:
		panel(cx-214,y-63,428,58,INK)
		txt("BỊ THƯƠNG    •    CÒN %d GIÂY" % maxi(0,ceili((net.bleed_end-now)/1000.0)),cx,y-39,18,RED,0.5)
		txt("WASD    Bò đến chỗ đồng đội để được cứu",cx,y-16,14,PAPER,0.5)
	if net.rescue_end>0:
		panel(cx-176,y,352,52,INK)
		var remaining=maxi(0,net.rescue_end-now)
		var title="ĐANG ĐƯỢC CỨU" if net.down else "GIỮ F   •   ĐANG CỨU"
		txt(title+"     %.1f s" % (remaining/1000.0),cx,y+25,16,TEAL,0.5)
		box(cx-158,y+36,316,5,NIGHT)
		box(cx-158,y+36,316*clampf(1.0-float(remaining)/net.rescue_duration,0,1),5,TEAL)
	elif mate:
		panel(cx-192,y,384,42,INK)
		txt("GIỮ F   •   Cứu "+mate.tag+"   /   6 s",cx,y+27,16,TEAL,0.5)

func _draw():
	width=size.x
	height=size.y
	cx=width/2
	cy=height/2
	var c=g.combat
	if g.online and g.net.reconnecting:
		box(0,0,width,height,Color("071722bb"))
		txt("ĐANG KẾT NỐI LẠI",cx,cy-12,36,GOLD,0.5)
		txt("Giữ chỗ    •    %d giây" % maxi(0,ceili((g.net.deadline-Time.get_ticks_msec())/1000.0)),cx,cy+39,19,TEAL,0.5)
		return
	if g.online and g.net.result!="":
		match_report()
		return
	if g.survival and g.zone.won:
		box(0,0,width,height,Color("071722cc"))
		txt("SỐNG SÓT",cx,cy-35,48,GOLD,0.5)
		txt("Bạn đã vượt qua cả 7 vòng bo tại Khe Gió.",cx,cy+12,18,PAPER,0.5)
		txt("ENTER    CHƠI LẠI",cx,cy+68,19,TEAL,0.5)
		return
	if gallery_open:
		gallery()
		return
	if g.gear.open:
		inventory()
		return
	if g.paused:
		menu()
		return
	if g.online and g.flight.phase!="ground":
		draw_entry()
		if not g.zone.expanded: draw_feed()
		return
	panel(30,26,237,68)
	draw_texture_rect(logo,Rect2(39,34,52,52),false)
	txt("KHE GIÓ" if g.survival else "DogG",104,57,23)
	compass()
	var mate=null
	if g.survival:
		txt("ONLINE   /   ĐỘI %d" % (g.net.side+1) if g.online else "SINH TỒN   /   ĐƠN",105,79,14,GOLD)
		panel(30,100,237,67,NIGHT)
		txt("WASD   Bò tìm đồng đội" if g.net.down else "F   Nhặt đồ       TAB   Kho",45,126,15)
		txt("F1   Menu        M   Bản đồ" if g.online else "F1   Trợ giúp     F6   Sân tập",45,151,15,LIGHT)
		g.zone.draw(self)
		if g.zone.expanded: return
		if g.online:
			crate_labels()
			if g.net.victory_left>0:
				panel(cx-241,70,482,62)
				txt("CHIẾN THẮNG    •    %d s" % ceili(g.net.victory_left),cx,97,20,GOLD,0.5)
				txt("TAB   Nhặt đồ từ hòm      /      ENTER   Kết quả",cx,120,15,TEAL,0.5)
			for peer in g.net.peers.values():
				if not peer.friend: continue
				var pos=peer.position+Vector3.UP*(peer.eye_height()+0.48)
				if peer.received and peer.visible and g.camera.is_position_in_frustum(pos):
					var at=g.camera.unproject_position(pos)
					var tag=("+  " if peer.down else "")+peer.tag+"   •   "+teammate_distance(peer)
					if not peer.down: tag+="   •   %d HP" % peer.hp
					txt(tag,at.x,at.y,15,RED if peer.down else TEAL,0.5,true,true)
			panel(30,171,237,31,NIGHT)
			txt("CÒN SỐNG   %d" % g.net.alive,42,192,14,TEAL)
			txt("L    Nhật ký",253,192,13,LIGHT,1)
			if g.hp>0:
				if g.task=="" and not g.primed and g.net.rescue_peer=="": mate=g.net.rescue_candidate()
				draw_rescue(mate)
	else:
		txt("BIA BẮN TRẢ" if c.hostile else "LUYỆN TẬP",105,79,14,RED if c.hostile else GOLD)
		panel(30,100,237,35,NIGHT)
		txt("HẠ  %02d" % c.kills,47,123,15)
		txt("TRÚNG  %d%%" % roundi(c.hits*100.0/maxi(c.shots,1)),249,123,15,TEAL,1)
		panel(width-225,26,195,140,NIGHT)
		keycap("F3",width-209,131,30,TEAL)
		txt("MẪU 3D",width-166,148,15)
		keycap("TAB",width-209,100,36,TEAL)
		txt("TRANG BỊ",width-166,117,15)
		keycap("F1",width-209,38)
		txt("ĐIỀU KHIỂN",width-166,55,15)
		keycap("F2",width-209,69,30,GOLD)
		txt("TẮT BẮN TRẢ" if c.hostile else "BẬT BẮN TRẢ",width-166,86,15)
	status(mate!=null)
	if not g.net.down and g.net.rescue_peer=="": crosshair(c)
	if g.hp<=0:
		box(0,0,width,height,Color("23181bcf"))
		txt("ĐÃ GỤC",cx,cy-36,48,RED,0.5)
		txt("KHE GIÓ    •    VÒNG %d" % (g.zone.phase+1) if g.survival else "ĐÃ HẠ %d BIA" % c.kills,cx,cy+10,19,PAPER,0.5)
		txt("ENTER    VỀ SẢNH" if g.online else "ENTER    CHƠI LẠI",cx,cy+73,20,GOLD,0.5)
	if g.online: combat_log()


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
	return (g.survival and id is int and g.gear.equipped(id)) or id in g.gear.bag or id in g.gear.RESERVES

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
		if over is String and over=="next_source":
			k.next_source()
			return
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
			var target=hit_area(targets,cursor)
			if target is int and source!=target:
				k.swap_primaries(source,target)
			elif k.kind(over) in k.ITEMS and not k.wearable(k.kind(over)) and k.ITEMS[k.kind(over)][1]!="supply": k.attach(over,source)
			elif g.survival and drop_zone(cursor): k.drop_gun(source)
			else: k.message="Thả súng lên một phụ kiện."
			return
		if can_discard(source) and drop_zone(cursor):
			if k.discard(source): scrolls[0]=0
			return
		var where=hit_area(targets,cursor)
		if source in k.stacks:
			if where is String and where=="bag": k.pickup_one(source)
			return
		if k.is_melee(source):
			if where=="bag": k.pickup_one(source)
			return
		if k.is_weapon(source):
			if where is int: k.pickup_one(source,where)
			elif where=="bag": k.pickup_one(source)
			return
		var item=k.kind(source)
		if item not in k.ITEMS: return
		if where is int:
			if k.ITEMS[item][1]=="supply": k.message="Cất gói vào ba lô rồi bấm vào gói để mở."
			elif k.wearable(item): k.message="Hãy thả vào ô bảo hộ."
			else: k.attach(source,where)
		elif where=="wear":
			if k.wearable(item): k.attach(source,k.selected)
			else: k.message="Đây là vị trí mũ, giáp và ba lô."
		elif where=="bag":
			if k.owner(source)>=0: k.detach(source)
			elif source not in k.bag: k.pickup_one(source)
		return
	if typeof(source)!=typeof(over) or source!=over: return
	if source is int:
		k.selected=source
		k.message="Đã chọn "+g.profile(source).name+" để lắp phụ kiện."
	elif source=="close": k.toggle()
	elif source=="drink":
		if g.boost>0: k.message="Bạn đang được tăng tốc."
		else:
			k.toggle()
			g.drink_energy()
	elif source in k.bag:
		if k.owner(source)>=0: k.detach(source)
		else: k.use_item(source)
	elif source in k.visible_loot(): k.pickup_one(source)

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
	var key=g.gear.models.current({"rounds":"ammo0","kits":"aid","ammo5":"ammo0","ammo6":"ammo1"}.get(id,id))
	var tint={"ammo5":Color("ffa57f"),"ammo6":Color("ffe25d")}.get(id,Color.WHITE)
	draw_preview(key,rect,tint)

func thumbnail_path(key):
	return "res://thumbs/"+key+(".svg" if key=="drink" else ".png")

func draw_preview(key,rect,tint=Color.WHITE):
	if not textures.has(key):
		textures[key]=load(thumbnail_path(key))
	var tex: Texture2D=textures[key]
	var scale_factor=rect.size/tex.get_size()
	var dims=(tex.get_size()*minf(scale_factor.x,scale_factor.y)).round()
	var dest=Rect2((rect.get_center()-dims/2).round(),dims)
	draw_texture_rect(tex,Rect2(dest.position+Vector2(1,3),dims),false,Color("06111b38"))
	draw_texture_rect(tex,dest,false,tint)

func stock_count(id):
	return g.gear.stock_count(id)

func bag_rows():
	var k=g.gear
	var rows=["ammo0","ammo5","ammo2","ammo1"]+k.loose()+["drink","ammo3","ammo4","kits","ammo6"]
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
		var stack=reserve or k.kind(id) in ["aid","rounds"]
		var name_text=k.label(id).split(" ×")[0]
		var item=k.kind(id)
		var weapon=k.is_weapon(id) or k.is_melee(id)
		var kind="SÚNG" if weapon else ("DỰ TRỮ" if reserve else k.LABELS[k.ITEMS[item][1]])
		if id in k.stacks: kind="TRÊN ĐẤT"
		if id in k.crate_items: kind="HÒM   •   "+k.crate_name(id).left(12)
		var valid=dragging and held is int and not reserve and not weapon and not k.wearable(item) and k.fits(item,held)
		var highlighted=row.has_point(cursor) or (held is String and id==held)
		var bg=Color("ffd58b") if highlighted else (Color("aae7cf") if valid else Color("dce2e3"))
		area(id,row,bg)
		if item in k.EXCLUSIVE or item in g.Weapons.AIRDROP: box(x,row.position.y,5,row.size.y,GOLD)
		var picture=Rect2(x+8,row.position.y+4,71,row.size.y-10)
		if weapon:
			draw_preview(item,picture)
			kind="CẬN CHIẾN" if k.is_melee(id) else g.Weapons.get_stats(item).caliber
		else: thumbnail(item,picture)
		box(x+87,y-16,1,32,Color("13293632"))
		txt(name_text,x+100,y,16,DARK_TEXT)
		txt(kind,x+100,y+17,11,Color("4b626e"))
		if k.is_weapon(id):
			if id in k.crate_items:
				var slot=k.pickup_slot(id)
				txt("Kéo đổi" if k.equipped(slot) else "Ô %d" % (slot+1),row.end.x-13,y-3,13,DARK_TEXT,1)
			txt("%d viên" % k.finds[id].ammo,row.end.x-13,y+14,13,DARK_TEXT,1)
		elif weapon: txt("Ô 6",row.end.x-13,y+14,13,DARK_TEXT,1)
		elif stack:
			txt("×%d" % stock_count(id),row.end.x-13,y+7,19,DARK_TEXT,1)
		else:
			txt(load_label(item),row.end.x-13,y+16,13,Color("485b63"),1)
			if item in k.PROTECT:
				txt("%d%%" % roundi(100.0*k.durability(id)/k.ITEMS[item][4]),row.end.x-13,y-2,13,DARK_TEXT,1)
	if ids.size()>count:
		var unit=rect.size.y/ids.size()
		box(rect.end.x-4,rect.position.y,4,rect.size.y-3,Color("3a4e59"))
		box(rect.end.x-4,rect.position.y+unit*scrolls[idx],4,unit*count,GOLD)
	if ids.is_empty():
		var center=rect.get_center()
		txt("Không có đồ gần bạn" if idx==0 else "Ba lô trống",center.x,center.y-10,17,PAPER,0.5)
		txt(("Tìm vật phẩm trong nhà và gần lối vào" if g.survival else "Tìm hòm sọc vàng hoặc hòm thả dù") if idx==0 else "Kéo đồ từ cột bên trái vào đây",center.x,center.y+17,14,LIGHT,0.5,false)

func gun_card(i,x,y):
	var k=g.gear
	var item=k.kind(held)
	var match_gun=dragging and k.is_weapon(held) and k.accepts(item,i)
	var swapping=dragging and held is int and held<2 and i<2 and held!=i
	match_gun=match_gun or swapping
	var valid=dragging and item in k.ITEMS and k.fits(item,i) and not k.wearable(item) and not k.has(item,i)
	var pistol=i==2
	var r=Rect2(x,y,508,166 if pistol else 216)
	targets[i]=r
	var tone=TEAL if valid or match_gun else (GOLD if i==k.selected else LIGHT)
	var head=Rect2(x,y,508,40)
	var image_area=Rect2(x,y+40,180 if pistol else 508,126 if pistol else 103)
	var active=head.has_point(cursor) or image_area.has_point(cursor)
	draw_rect(r,Color("1b2d39fa"))
	draw_rect(head,Color("30544e") if valid or match_gun else (Color("38505e") if active else Color("283d4d")))
	keycap(str(i+1),x+12,y+9,28,tone)
	if not k.equipped(i):
		txt("SÚNG LỤC" if pistol else "SÚNG CHÍNH %d" % (i+1),x+52,y+26,15,tone)
		txt("+",r.get_center().x,r.get_center().y+15,34,tone,0.5)
		txt("Thả để chuyển súng" if swapping else ("Chỉ dùng súng lục" if pistol else "Súng trường, SMG, bắn tỉa hoặc shotgun"),r.get_center().x,r.get_center().y+47,14,LIGHT,0.5,false)
		if match_gun: draw_rect(r,TEAL,false,3)
		return
	var p=g.profile(i)
	txt(p.name,x+51,y+26,16,PAPER)
	txt("SÚNG LỤC" if pistol else "SÚNG CHÍNH %d" % (i+1),x+184,y+26,11,tone)
	txt(p.caliber,x+385,y+26,13,LIGHT,1)
	txt("%d / %d" % [g.ammo[i],g.stock(i)],x+493,y+27,18,tone,1)
	draw_rect(image_area,Color("3d5564") if active else Color("344958"))
	draw_preview(k.guns[i],image_area.grow(-3 if not pistol else -10))
	if not pistol:
		txt("%d v/ph" % p.rpm,x+15,y+64,12,LIGHT)
		if k.family(i)==g.Weapons.SHOTGUN: txt("9 hạt / phát",x+15,y+84,12,LIGHT)
	for j in (4 if pistol else 5):
		var field=TYPES[j]
		var id=k.mounts[i].get(field,"")
		var key=Rect2(x+14+j*98,y+148,88,60)
		if pistol: key=Rect2(x+193+j*78,y+68,71,69)
		var fits=valid and k.ITEMS[item][1]==field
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
	if valid or match_gun or i==k.selected:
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
		var fits=dragging and k.kind(held) in k.ITEMS and k.ITEMS[k.kind(held)][1]==field
		draw_rect(cell,TEAL if fits else Color("516977"),false,2 if fits else 1)
		txt(SHORT[field].to_upper(),c.x,c.y-32,12,PAPER,0.5)
		txt("Trống" if item=="" else ("Cấp "+item.right(1) if field=="pack" else "%d ĐB" % k.life[item]),c.x,c.y+42,13,LIGHT if item=="" else TEAL,0.5)

func load_label(id):
	var k=g.gear
	if not g.survival: return "Tải %d" % k.weight(id)
	return "Đeo" if k.wearable(id) else "1 ô"

func comparison(source,x,y):
	var k=g.gear
	var id=k.kind(source)
	var sel=k.selected
	if dragging:
		var destination=hit_area(targets,cursor)
		if destination is int: sel=destination
		if held is int: sel=held
	var data=k.ITEMS[id]
	var field=data[1]
	var current=(k.armor if k.wearable(id) else k.mounts[sel]).get(field,"")
	if current==source: current=""
	var ok=k.fits(id,sel) or field=="supply"
	var baseline=k.ITEMS[current][0] if current!="" else "Mặc định"
	txt(data[0],x+14,y+27,18,GOLD if id in k.EXCLUSIVE else PAPER)
	txt(load_label(id),x+326,y+27,14,LIGHT,1)
	txt("%d ô chứa đồ" % k.pack_space(id) if g.survival and id in k.PACKS else data[3],x+14,y+49,14,LIGHT,0,false)
	if not ok:
		txt("Không phù hợp với "+g.profile(sel).name if k.equipped(sel) else "Ô súng đang trống",x+14,y+89,15,RED)
		var supported=[]
		for i in 3:
			if k.fits(id,i): supported.append(g.profile(i).name)
		txt("Dùng cho   "+", ".join(supported),x+14,y+119,12,PAPER)
		return
	if field=="supply":
		txt("Bấm vào gói trong ba lô để thêm vào dự trữ.",x+14,y+99,14,PAPER,0,false)
		return
	txt("SO VỚI   "+baseline,x+14,y+75,13,GOLD)
	if not k.wearable(id): txt(g.profile(sel).name,x+326,y+75,13,LIGHT,1)
	var rows=k.compare(source,current,sel)
	for i in rows.size():
		var row=rows[i]
		var top=y+86+30*i
		var diff=(row[2]-row[1])*row[4]
		box(x+14,top,314,1,Color("415460"))
		txt(row[0],x+14,top+21,13,PAPER,0,false)
		txt(str(row[1])+row[3],x+221,top+21,14,LIGHT,1)
		var change="▲ " if diff>0 else ("▼ " if diff<0 else "")
		txt(change+str(row[2])+row[3],x+326,top+21,14,TEAL if diff>0 else (RED if diff<0 else PAPER),1)

func ground_weapon(id,x,y):
	var data=g.gear.finds[id]
	var p=g.Weapons.get_stats(data.item)
	txt(p.name,x+14,y+32,20,GOLD)
	txt(p.caliber,x+326,y+31,15,LIGHT,1)
	var dest=g.gear.pickup_slot(id)
	var target=hit_area(targets,cursor)
	if dragging and target is int and g.gear.accepts(data.item,target): dest=target
	txt("Ô %d    •    %d viên/phút" % [dest+1,p.rpm],x+14,y+62,15,PAPER)
	txt("Đầu / thân / chi",x+14,y+93,14,LIGHT)
	txt("%d / %d / %d" % p.damage,x+326,y+93,15,PAPER,1)
	txt("Giật ngang / dọc",x+14,y+119,14,LIGHT)
	txt("%d / %d mrad" % [p.horizontal,p.vertical],x+326,y+119,15,PAPER,1)
	var warning="Thay "+g.profile(dest).name+" và thả phụ kiện" if g.gear.equipped(dest) else "Bấm để trang bị"
	if id in g.gear.crate_items and g.gear.equipped(dest) and not dragging:
		warning="Kéo vào ô 3 để thay súng lục" if dest==2 else "Kéo vào ô 1 hoặc 2 để thay súng chính"
	if data.has("mounts") and not data.mounts.is_empty():
		var parts=[]
		for part in data.mounts.values(): parts.append(ABBR[part])
		txt("Đi kèm   "+", ".join(parts),x+14,y+143,12,GOLD)
	txt(warning,x+14,y+170,14,TEAL)

func weapon_stats(weapon,x,y):
	var k=g.gear
	var equipped=g.slot if g.slot<3 else g.last_gun
	if not k.equipped(equipped): equipped=weapon
	var values=[]
	for i in [equipped,weapon]:
		var p=g.profile(i)
		var recoil=g.recoil(i)
		var reload_time=k.reload_time(i)
		values.append([p.caliber,p.rpm,"%d / %d / %d" % p.damage,
			"%.1f / %.1f" % [recoil.x,recoil.y],"%d / %.2f" % [k.capacity(i),reload_time],
			"%d / %.1f" % [p.speed,500*pow(25.0/p.speed,2)]])
	txt("THÔNG SỐ",x+12,y+23,13,GOLD)
	txt(g.profile(equipped).name,x+223,y+23,12,LIGHT,1)
	txt(g.profile(weapon).name,x+330,y+23,12,TEAL,1)
	var labels=["Cỡ đạn","Viên / phút","Đầu / thân / chi","Ngang / dọc (mrad)","Băng / nạp (s)","m/s  /  rơi 25 m (cm)"]
	for i in labels.size():
		var top=y+31+i*25
		box(x+12,top,318,1,Color("415460"))
		txt(labels[i],x+12,top+18,12,PAPER,0,false)
		txt(values[0][i],x+223,top+18,12,LIGHT,1)
		txt(values[1][i],x+330,top+18,12,TEAL,1)

func reserve_info(id,x,y):
	var k=g.gear
	var index=k.RESERVES.find(k.kind(id))
	txt(k.label(id),x+14,y+30,18,PAPER)
	txt("×%d" % stock_count(id),x+326,y+30,19,GOLD,1)
	thumbnail(k.kind(id),Rect2(x+12,y+54,106,88))
	if k.kind(id)=="drink":
		txt("Tăng tốc chạy 18% trong 30 giây",x+125,y+74,12,GOLD)
		txt("Bấm để nhặt" if id in k.stacks else "Bấm để uống hoặc nhấn Y",x+125,y+102,13,PAPER)
		return
	if id in k.stacks:
		txt("TRONG HÒM" if id in k.crate_items else "TRÊN ĐẤT",x+138,y+74,13,TEAL)
		txt("Bấm để nhặt chồng này",x+138,y+100,14,LIGHT,0,false)
		return
	txt("DỰ TRỮ",x+138,y+74,13,TEAL)
	txt("1 ô cho cả chồng" if g.survival else "Không tính vào tải ba lô",x+138,y+98,14,LIGHT,0,false)
	var line=y+121
	for i in 3:
		if k.equipped(i) and g.profile(i).pool==index:
			txt("%s  %d / %d" % [g.profile(i).name,g.ammo[i],k.capacity(i)],x+138,line,13,PAPER)
			line+=20

func inventory():
	var k=g.gear
	var x=round(cx-653)
	var y=round(cy-361)
	var nearby=k.visible_loot()
	var bag=bag_rows()
	buttons.clear()
	targets.clear()
	regions.clear()
	box(0,0,width,height,Color("09162482"))
	panel(x,y,1306,52,Color("101f29f7"))
	draw_texture_rect(logo,Rect2(x+12,y+5,42,42),false)
	txt("KHO ĐỒ",x+66,y+35,23)
	txt("F3   MẪU 3D",x+1144,y+32,14,TEAL,1)
	var nx=x
	var bx=x+354
	var gy=y+62
	inventory_bounds=Rect2(x,y,1306,722)
	targets["bag"]=Rect2(bx,gy,334,618)
	targets["ground"]=Rect2(nx,gy,342,424)
	targets["discard"]=Rect2(x+700,gy+329,88,289)
	var dropping=dragging and can_discard(held)
	var discard_now=dropping and drop_zone(cursor)
	var hint=k.message
	if dragging:
		if held is int:
			hint="Thả lên phụ kiện để lắp."
			if held<2: hint="Kéo sang ô %d để đổi chỗ. " % (2-held)+hint
			if g.survival: hint+=" Kéo ra ngoài để vứt."
		elif k.is_melee(held): hint="Kéo vào ba lô để đổi vũ khí cận chiến."
		elif k.is_weapon(held): hint="Thả vào ô súng sáng xanh hoặc ba lô để nhặt."
		elif held in k.stacks: hint="Thả chồng đồ vào ba lô để nhặt."
		elif discard_now: hint="Thả chuột để vứt xuống đất. Chuột phải để hủy."
		elif held in k.RESERVES: hint="Kéo ra ngoài viền đỏ để vứt cả chồng."
		elif k.wearable(k.kind(held)): hint="Thả vào ô trang bị hoặc ba lô."
		elif k.ITEMS[k.kind(held)][1]=="supply": hint="Thả vào ba lô. Bấm vào gói trong ba lô để mở."
		else: hint="Thả lên súng có ô sáng xanh để lắp phụ kiện."
	txt(hint,x+205,y+33,16,LIGHT,0,false)
	area("close",Rect2(x+1174,y+9,120,34),GOLD)
	txt("TAB   ĐÓNG",x+1234,y+32,14,INK,0.5)
	draw_rect(targets.bag,Color("111e29f7"))
	draw_rect(targets.ground,Color("111e29ed"))
	txt("BA LÔ",bx+12,gy+29,18,GOLD)
	txt("%d / %d%s" % [k.used(),k.limit_space()," ô" if g.survival else ""],bx+321,gy+29,17,TEAL,1)
	box(bx+12,gy+38,310,4,Color("344852"))
	box(bx+12,gy+38,310.0*k.used()/k.limit_space(),4,TEAL)
	var title_near="GẦN ĐÂY   ·   %d" % nearby.size()
	var boxes=k.nearby_boxes()
	if k.loot_source!="":
		title_near="HÒM   /   "+k.crates[k.loot_source].tag.left(12)
	elif not boxes.is_empty(): title_near="MẶT ĐẤT   ·   %d" % nearby.size()
	txt(title_near,nx+12,gy+28,17,GOLD)
	if not boxes.is_empty():
		var next=boxes.find(k.loot_source)+1
		var button="Q   MẶT ĐẤT" if next>=boxes.size() else "Q   HÒM %d" % (next+1)
		area("next_source",Rect2(nx+219,gy+6,114,31),TEAL)
		txt(button,nx+276,gy+27,13,INK,0.5)
	elif not nearby.is_empty(): txt("F   NHẶT 1 MÓN",nx+329,gy+27,12,LIGHT,1)
	list_items(nearby,0,Rect2(nx+5,gy+43,334,378),6)
	list_items(bag,1,Rect2(bx+5,gy+50,326,565),10)
	worn_cells(x+700,gy)
	for i in 3: gun_card(i,x+798,gy+i*226)
	var over=hit_area(buttons,cursor)
	if k.kind(held) in k.ITEMS or k.is_weapon(held) or k.is_melee(held): focus=held
	elif k.kind(over) in k.ITEMS or k.is_weapon(over) or k.is_melee(over): focus=over
	if focus not in k.bag and focus not in nearby: focus=(nearby+k.loose()+[""])[0]
	var info_y=gy+433
	box(nx,info_y,342,185,Color("192b37fc"))
	if dragging and k.kind(held) in k.RESERVES: reserve_info(held,nx,info_y)
	elif dragging and held is int and k.kind(over) in k.ITEMS: comparison(over,nx,info_y)
	elif not dragging and over is int: weapon_stats(over,nx,info_y)
	elif not dragging and k.kind(over) in k.RESERVES: reserve_info(over,nx,info_y)
	elif k.is_melee(focus):
		txt(k.label(focus),nx+14,info_y+32,20,GOLD)
		txt("Ô 6   •   Chém ngang",nx+14,info_y+66,15,PAPER)
		txt("Đã trang bị món này." if k.kind(focus)==k.models.current("melee") else "Bấm để đổi và thả món cũ.",nx+14,info_y+108,15,TEAL)
	elif k.is_weapon(focus): ground_weapon(focus,nx,info_y)
	elif focus=="" and not k.equipped(k.selected): txt("Nhặt súng trong khu dân cư",nx+171,info_y+94,16,LIGHT,0.5)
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
		var title=g.profile(held).name if held is int else k.label(held)
		if k.kind(held) in k.RESERVES: title+=" ×%d" % stock_count(held)
		var p=Vector2(clampf(cursor.x+15,0,width-242),clampf(cursor.y+14,0,height-56))
		panel(p.x,p.y,240,54,RED if discard_now else GOLD)
		if k.is_weapon(held) or k.is_melee(held): draw_preview(k.kind(held),Rect2(p.x+6,p.y+4,63,43))
		elif held is int: draw_preview(k.guns[held],Rect2(p.x+6,p.y+4,63,43))
		else: thumbnail(k.kind(held),Rect2(p.x+6,p.y+4,63,43))
		txt(title,p.x+76,p.y+33,14,DARK_TEXT)

const PER_PAGE=15
var gallery_open=false
var gallery_slot=0
var page=0
var entries=[]
var cards={}

func open_gallery():
	clear_drag()
	if entries.is_empty():
		for id in g.gear.models.VARIANTS:
			for i in g.gear.models.VARIANTS[id].size():
				if g.survival and (id in g.gear.EXCLUSIVE or g.gear.models.key(id,i) in g.Weapons.AIRDROP): continue
				entries.append([id,i])
	gallery_slot=g.gear.selected if g.gear.open else g.slot
	if gallery_slot>=2: gallery_slot=0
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
			KEY_1,KEY_2: gallery_slot=event.keycode-KEY_1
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
					if not g.survival:
						g.gear.change_model(pair[0],pair[1],gallery_slot if pair[0] in ["gun0","gun1"] else -1)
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
	txt("DANH MỤC   /   KHE GIÓ" if g.survival else "MẪU 3D   /   SÂN TẬP",x+45,y+40,23)
	txt("Đồ thường có trên bản đồ. Tìm súng và trang bị hiếm trong hòm tiếp tế." if g.survival else "Đang chọn súng chính %d   •   Nhấn 1 hoặc 2 để đổi ô. Súng lục luôn vào ô 3." % (gallery_slot+1),x+45,y+64,16,LIGHT,0,false)
	cards.close=Rect2(x+1062,y+22,146,42)
	draw_rect(cards.close,TEAL if cards.close.has_point(cursor) else GOLD)
	txt("F3    ĐÓNG",x+1135,y+49,16,INK,0.5)
	for j in mini(PER_PAGE,entries.size()-page*PER_PAGE):
		var k=page*PER_PAGE+j
		var id=entries[k][0]
		var index=entries[k][1]
		var active=kit.key(id,index) in g.gear.guns if id in kit.SUFFIX else (kit.choices.get(id,0)==index and not g.survival)
		var pos=Vector2(x+24+(j%5)*239,y+88+floori(j/5.0)*173)
		var r=Rect2(pos,Vector2(228,162))
		cards[k]=r
		var hover=r.has_point(cursor)
		var color=TEAL if active else GOLD if hover else LIGHT
		draw_rect(r,Color("2b4a49") if active else Color("253949"))
		var slot=kit.HELD.find(id)
		var label=g.NAMES[slot] if slot>=0 else g.gear.ITEMS[id][0].to_upper()
		if slot in [0,1,2]:
			var p=g.Weapons.get_stats(kit.key(id,index))
			txt(p.name,pos.x+10,pos.y+22,14,color)
			txt(p.caliber,pos.x+196,pos.y+22,12,LIGHT,1)
			if active: txt("✓",pos.x+218,pos.y+22,15,TEAL,1)
			draw_rect(Rect2(pos+Vector2(6,31),Vector2(216,79)),Color("e6e7dc") if hover else Color("bccdcd"))
			draw_preview(kit.key(id,index),Rect2(pos+Vector2(9,33),Vector2(210,74)))
			txt("%d v/ph" % p.rpm,pos.x+10,pos.y+130,13,GOLD)
			txt("%d / %d / %d" % p.damage,pos.x+216,pos.y+130,13,PAPER,1)
			txt("Giật ngang / dọc",pos.x+10,pos.y+151,12,LIGHT,0,false)
			txt("%d / %d mrad" % [p.horizontal,p.vertical],pos.x+216,pos.y+151,12,LIGHT,1)
			if active or hover: draw_rect(r,color,false,2)
			continue
		draw_rect(Rect2(pos+Vector2(6,33),Vector2(216,94)),Color("e6e7dc") if hover else Color("bccdcd"))
		draw_preview(kit.key(id,index),Rect2(pos+Vector2(10,37),Vector2(208,86)))
		txt(label,pos.x+10,pos.y+23,13,color)
		if active: txt("✓",pos.x+216,pos.y+23,16,TEAL,1)
		var title=kit.title(id,index) if kit.VARIANTS[id].size()>1 else label.capitalize()
		txt(title,pos.x+114,pos.y+151,14,PAPER,0.5)
		if active or hover: draw_rect(r,color,false,2)
	txt("← →   Chuyển trang       •       Sát thương theo thứ tự đầu / thân / tay chân",x+24,y+651,16,LIGHT,0,false)
	txt("TRANG   %d / %d" % [page+1,ceili(float(entries.size())/PER_PAGE)],x+1050,y+652,16,PAPER,0.5)
	cards.prev=Rect2(x+899,y+625,78,40)
	cards.next=Rect2(x+1130,y+625,78,40)
	for id in ["prev","next"]:
		draw_rect(cards[id],GOLD if cards[id].has_point(cursor) else LIGHT)
		txt("←" if id=="prev" else "→",cards[id].get_center().x,y+652,22,INK,0.5)
