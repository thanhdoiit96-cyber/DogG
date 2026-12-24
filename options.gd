extends ColorRect

const PATH="user://preferences.cfg"
const GOLD=Color("ffc15a")
const MINT=Color("6de4c7")
const WHITE=Color("fff7e5")
const GRAY=Color("afc4cb")
const INK=Color("10212c")
const TILE=Color("263e4b")
var cfg=ConfigFile.new()
var page=Control.new()
var face=SystemFont.new()
var sensitivity=1.0
var show_feed=true
var g
var offset=0
var profile=""

func setup(game):
	g=game
	face.font_names=PackedStringArray(["Segoe UI","Arial"])
	face.font_weight=700
	color=Color("061018c9")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(page)
	page.set_anchors_preset(PRESET_CENTER)
	page.position=size*0.5-Vector2(398,284)
	resized.connect(func(): page.position=size*0.5-Vector2(398,284))
	z_index=80
	hide()
	cfg.load(PATH)
	apply()

func option(key,fallback):
	return cfg.get_value("settings",key,fallback)

func apply():
	sensitivity=clampf(float(option("mouse",100)),25,250)/100.0
	show_feed=option("feed",true)
	var volume=clampf(float(option("volume",100)),0,100)
	AudioServer.set_bus_mute(0,volume==0)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(0.0001,volume/100)))
	if g.in_menu and is_instance_valid(g.net.menu): g.net.menu.music_volume()
	get_viewport().msaa_3d=Viewport.MSAA_2X if option("aa",true) else Viewport.MSAA_DISABLED
	if DisplayServer.get_name()!="headless":
		var full=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
		if full!=option("full",false):
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if option("vsync",true) else DisplayServer.VSYNC_DISABLED)

func save_option(key,value):
	cfg.set_value("settings",key,value)
	apply()

func close():
	if not visible: return
	hide()
	if cfg.save(PATH)!=OK: push_warning("Không lưu được cài đặt")

func clear_page(title,subtitle):
	for node in page.get_children():
		page.remove_child(node)
		node.queue_free()
	show()
	bar(0,0,796,568,INK)
	bar(0,0,6,108,GOLD)
	caption(title,36,21,530,29,WHITE)
	caption(subtitle,37,63,690,15,GRAY)
	bar(36,107,724,1,TILE)
	button("Đóng   Esc",627,28,133,close)

func place(node,x,y,w,h,pt):
	page.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)
	node.add_theme_font_override("font",face)
	node.add_theme_font_size_override("font_size",pt)
	return node

func bar(x,y,w,h,tint):
	var r=place(ColorRect.new(),x,y,w,h,14)
	r.color=tint
	r.mouse_filter=MOUSE_FILTER_IGNORE

func caption(text,x,y,w,pt=16,tint=WHITE):
	var l=place(Label.new(),x,y,w,36,pt)
	l.clip_text=true
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.text=text
	l.add_theme_color_override("font_color",tint)
	return l

func button(text,x,y,w,callback):
	var b=place(Button.new(),x,y,w,42,16)
	b.text=text
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	for state in ["normal","hover","pressed"]:
		var style=StyleBoxFlat.new()
		style.bg_color=TILE if state=="normal" else Color("396057")
		style.set_corner_radius_all(4)
		b.add_theme_stylebox_override(state,style)
	return b

func slider(key,title,y,low,high,initial=100):
	caption(title,38,y,272,18)
	var value=caption("",685,y,82,17,MINT)
	var s=place(HSlider.new(),320,y+9,336,22,16)
	s.min_value=low
	s.max_value=high
	s.step=1
	s.value=option(key,initial)
	value.text="%d%%" % s.value
	s.value_changed.connect(func(v):
		value.text="%d%%" % v
		save_option(key,v))

func toggle(key,title,y,default_on=true):
	caption(title,38,y,440,18)
	var b=button("",591,y-4,169,func():
		save_option(key,not option(key,default_on))
		settings())
	b.text="BẬT" if option(key,default_on) else "TẮT"
	b.add_theme_color_override("font_color",MINT if option(key,default_on) else GRAY)

func settings():
	clear_page("CÀI ĐẶT","Thay đổi có hiệu lực ngay và được lưu trên máy khi đóng.")
	slider("volume","Âm lượng tổng",119,0,100)
	slider("music","Nhạc nền sảnh",165,0,100,35)
	slider("mouse","Độ nhạy chuột",211,25,250)
	bar(36,259,724,1,TILE)
	toggle("full","Toàn màn hình",275,false)
	toggle("vsync","Đồng bộ dọc (VSync)",327)
	toggle("aa","Khử răng cưa 2×",379)
	toggle("feed","Thông báo hạ gục",431)
	button("Khôi phục mặc định",36,498,224,func():
		if cfg.has_section("settings"): cfg.erase_section("settings")
		apply()
		settings())
	button("Hoàn tất",591,498,169,close)

func record(nickname,outcome,kills,assists,damage,seconds,custom=false,xp=0):
	var rows=cfg.get_value("history",nickname.uri_encode(),[])
	rows.push_front([Time.get_datetime_string_from_system(false,true).substr(0,16),outcome,kills,assists,damage,seconds,custom,xp])
	if rows.size()>50: rows.resize(50)
	cfg.set_value("history",nickname.uri_encode(),rows)
	cfg.set_value("local","last",nickname)
	if cfg.save(PATH)!=OK: push_warning("Không lưu được lịch sử trận đấu")

func history(nickname="",start=0):
	profile=nickname.strip_edges()
	if profile=="": profile=cfg.get_value("local","last","Guard")
	offset=start
	var rows=cfg.get_value("history",profile.uri_encode(),[])
	var regular=0
	var wins=0
	var kills=0
	var assists=0
	for row in rows:
		if row.size()>6 and row[6]: continue
		regular+=1
		if row[1]=="CHIẾN THẮNG": wins+=1
		kills+=int(row[2])
		assists+=int(row[3])
	clear_page("LỊCH SỬ    /    "+profile,"Tối đa 50 trận online gần đây trên máy này, theo tên hiển thị.")
	caption("%d TRẬN THƯỜNG    /    %d THẮNG    /    %d HẠ GỤC    /    %d HỖ TRỢ" % [regular,wins,kills,assists],37,117,722,18,GOLD)
	var xs=[39,222,404,471,556,671,766]
	var labels=["THỜI ĐIỂM","KẾT QUẢ","HẠ","HỖ TRỢ","SÁT THƯƠNG","THỜI GIAN"]
	for j in 6: caption(labels[j],xs[j],165,xs[j+1]-xs[j],13,GRAY)
	if rows.is_empty(): caption("Chưa có kết quả trận đấu cho tên này.",39,254,712,18)
	for i in mini(7,rows.size()-offset):
		var row=rows[i+offset]
		var y=202+i*40
		if i%2==0: bar(31,y,733,38,TILE)
		for j in 6:
			var val=str(row[j]) if j!=5 else "%02d:%02d" % [int(row[5])/60,int(row[5])%60]
			if j==0 and row.size()>6 and row[6]: val="Custom   "+val.substr(5)
			caption(val,xs[j],y,xs[j+1]-xs[j],15,MINT if j==1 and row[1]=="CHIẾN THẮNG" else WHITE)
	if offset>0: button("Trang trước",36,498,154,func(): history(profile,offset-7))
	if offset+7<rows.size(): button("Trang sau",606,498,154,func(): history(profile,offset+7))
