extends Control

const GOLD=Color("ffc15a")
const MINT=Color("6de4c7")
const WHITE=Color("fff7e5")
const GRAY=Color("afc4cb")
const INK=Color("10212c")
const TILE=Color("263e4b")
const ICON=preload("res://sun.svg")
var g
var net
var page=Control.new()
var normal=SystemFont.new()
var bold=SystemFont.new()
var player_name
var code
var message
var header
var action
var update_panel
var update_label
var update_button

func setup(game):
	g=game
	net=g.net
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	normal.font_names=PackedStringArray(["Segoe UI","Arial"])
	bold.font_names=normal.font_names
	bold.font_weight=800
	add_child(page)
	if Updates.enabled:
		print("Update controls initialized")
		setup_updates()
	Updates.lobby_ready.call_deferred()
	resized.connect(layout)
	layout()
	refresh()

func setup_updates():
	update_panel=Panel.new()
	update_panel.add_theme_stylebox_override("panel",style(Color("0b1b26ef")))
	add_child(update_panel)
	update_panel.size=Vector2(378,68)
	var title=label("RED MESA    /    v"+Updates.version(Updates.build),16,5,208,14,WHITE)
	update_label=label("",16,32,208,14,MINT,false)
	update_button=button("",224,13,140,42,update_action)
	for control in [title,update_label,update_button]:
		control.reparent(update_panel,false)
	Updates.changed.connect(update_status)
	update_status()

func update_status():
	update_label.text=Updates.detail
	update_label.add_theme_color_override("font_color",GOLD if Updates.state in ["available","error"] else MINT)
	update_button.text={"available":"Cập nhật","ready":"Mở lại game","checking":"Đang kiểm tra","downloading":"Đang tải","error":"Thử lại"}.get(Updates.state,"Kiểm tra")
	update_button.disabled=Updates.state in ["checking","downloading"]
	update_button.add_theme_stylebox_override("normal",style(Color("206451") if Updates.state in ["available","ready"] else TILE))

func _process(_dt):
	if update_panel and update_panel.visible and Updates.state=="downloading":
		var percent=roundi(100.0*Updates.request.get_downloaded_bytes()/Updates.release.bytes)
		update_label.text="Đang tải    %d%%" % clampi(percent,0,100)

func update_action():
	if not net.state.is_empty() or net.socket: return
	match Updates.state:
		"available": Updates.download()
		"ready": Updates.restart()
		_: Updates.check()

func layout():
	if update_panel: update_panel.position=Vector2(size.x-408,30)
	page.position=Vector2(roundf((size.x-1366)*0.5)+70,roundf((size.y-768)*0.5)+45)
	queue_redraw()

func _draw():
	var p=page.position
	draw_rect(Rect2(Vector2.ZERO,size),Color("12243324"))
	var dark=Color("061019f0")
	var clear=Color("06101900")
	var left=p.x+426
	var right=left+525
	draw_rect(Rect2(0,0,left,size.y),dark)
	draw_polygon(PackedVector2Array([Vector2(left,0),Vector2(right,0),Vector2(right,size.y),Vector2(left,size.y)]),PackedColorArray([dark,clear,clear,dark]))
	draw_texture_rect(ICON,Rect2(p+Vector2(0,3),Vector2(68,68)),false)
	draw_string(bold,p+Vector2(83,56),"RED MESA",HORIZONTAL_ALIGNMENT_LEFT,-1,54,WHITE)
	draw_rect(Rect2(p+Vector2(0,96),Vector2(39,3)),GOLD)
	draw_string(bold,p+Vector2(52,103),"KHE GIÓ     /     SINH TỒN THEO ĐỘI",HORIZONTAL_ALIGNMENT_LEFT,-1,16,GOLD)
	draw_rect(Rect2(p+Vector2(0,124),Vector2(480,440)),Color("10212cf5"))
	draw_rect(Rect2(p+Vector2(0,124),Vector2(5,49)),MINT)
	draw_rect(Rect2(p+Vector2(0,590),Vector2(480,1)),Color("b7d0d453"))
	var x=size.x-275
	var y=size.y-69
	draw_rect(Rect2(x,y,237,39),Color("10212ccc"))
	draw_circle(Vector2(x+19,y+20),4,MINT if not net.state.is_empty() else GOLD)
	draw_string(bold,Vector2(x+33,y+25),"CLOUDFLARE   /   ONLINE" if not net.state.is_empty() else "KHE GIÓ   /   CHỢ ĐỒI",HORIZONTAL_ALIGNMENT_LEFT,-1,14,WHITE)

func place(widget,x,y,w,h,pt=16,strong=true):
	page.add_child(widget)
	widget.position=Vector2(x,y)
	widget.size=Vector2(w,h)
	widget.add_theme_font_override("font",bold if strong else normal)
	widget.add_theme_font_size_override("font_size",pt)
	return widget

func label(text,x,y,w,pt=16,color=WHITE,strong=true):
	var l=place(Label.new(),x,y,w,29,pt,strong)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	l.text=text
	l.add_theme_color_override("font_color",color)
	return l

func style(color):
	var s=StyleBoxFlat.new()
	s.bg_color=color
	s.set_corner_radius_all(4)
	s.content_margin_left=12
	s.content_margin_right=12
	return s

func button(text,x,y,w,h,callback,primary=false):
	var b=place(Button.new(),x,y,w,h,17 if primary else 15)
	b.text=text
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.pressed.connect(callback)
	var bg=GOLD if primary else TILE
	for key in ["normal","hover","pressed","focus"]:
		b.add_theme_stylebox_override(key,style(bg if key=="normal" else bg.lightened(0.13)))
		b.add_theme_color_override("font_color" if key=="normal" else "font_"+key+"_color",INK if primary else WHITE)
	return b

func field(hint,x,y,w,limit):
	var input=place(LineEdit.new(),x,y,w,48,18,false)
	input.placeholder_text=hint
	input.max_length=limit
	input.add_theme_stylebox_override("normal",style(Color("0a1821")))
	var focus=style(Color("112833"))
	focus.border_color=MINT
	focus.set_border_width_all(1)
	input.add_theme_stylebox_override("focus",focus)
	input.add_theme_color_override("font_color",WHITE)
	return input

func status(text,warning=false):
	message.text=text
	message.add_theme_color_override("font_color",Color("ff9279") if warning else MINT)

func refresh():
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	queue_redraw()
	var s=net.state
	if update_panel: update_panel.visible=s.is_empty()
	message=label("",25,513,432,14,MINT,false)
	label("NGOẠI TUYẾN",0,602,230,14,GRAY)
	button("Chơi đơn",0,644,156,46,g.start_play)
	button("Sân tập",166,644,156,46,func(): g.switch_scene(true,true))
	button("Thoát",332,644,148,46,func(): get_tree().quit())
	if s.is_empty():
		label("TỔ ĐỘI ONLINE",25,147,420,23)
		label("Chọn tên hiển thị để vào sảnh.",25,185,430,16,GRAY,false)
		player_name=field("Tên của bạn",25,236,430,16)
		player_name.text=Engine.get_meta("nickname","")
		player_name.text_submitted.connect(func(_value): connect_now())
		action=button("TẠO ĐỘI  /  VÀO SẢNH",25,302,430,56,connect_now,true)
		label("01    Đội từ 1 đến 3 người",25,386,425,17)
		label("02    Tìm trận hoặc mở phòng custom",25,426,425,17)
		label("03    Chia sẻ mã để mời bạn bè",25,466,425,17)
		status("Máy chủ Cloudflare   •   Hai đội đối đầu")
		return
	label("ĐỘI   %d / 3" % s.members.size(),25,143,180,20)
	button("Mã đội   "+s.team+"   ⧉",229,139,226,37,func(): copy_code(s.team))
	for i in 3:
		var name_tag="—   Chỗ trống"
		if i<s.members.size():
			var member=s.members[i]
			name_tag=member.name+("   •   Bạn" if member.id==s.id else "")
		label("%02d    " % (i+1)+name_tag,25,186+i*31,284,16,WHITE if i<s.members.size() else GRAY)
		if i==0: label("ĐỘI TRƯỞNG",331,186,123,13,GOLD)
	if s.queued or s.room!="":
		if s.queued:
			label("ĐANG TÌM ĐỐI THỦ…",25,318,420,21,GOLD)
			label("Trận sẽ bắt đầu khi có đội khác.",25,356,425,16,GRAY,false)
		else:
			button("MÃ PHÒNG   "+s.room+"   ⧉",25,293,430,45,func(): copy_code(s.room))
			var rivals=[]
			for m in s.rivals: rivals.append(m.name)
			label("Chờ đội đối thủ nhập mã phòng…" if rivals.is_empty() else "Đối thủ   /   "+", ".join(rivals),25,348,430,16,GRAY)
			if s.host and s.leader and not rivals.is_empty():
				button("BẮT ĐẦU",25,390,430,48,func(): net.send({"op":"start"}),true)
			elif not s.host: status("Chờ chủ phòng bắt đầu trận.")
		if s.leader: button("Hủy tìm" if s.queued else "Rời phòng",25,453,430,45,func(): net.send({"op":"cancel"}))
		else: leave_button()
	elif s.leader:
		code=field("Nhập mã",25,296,140,6)
		button("Vào đội",174,296,130,48,func(): submit("join"))
		button("Vào phòng",313,296,142,48,func(): submit("enter"))
		button("TÌM TRẬN",25,362,430,54,func(): net.send({"op":"queue"}),true)
		button("Tạo custom",25,433,216,48,func(): net.send({"op":"create"}))
		button("Rời đội" if s.members.size()>1 else "Đổi tên",251,433,204,48,leave)
		status("Bấm vào mã đội để sao chép và mời bạn.")
	else:
		label("Đang chờ đội trưởng chọn trận.",25,329,430,18,GOLD)
		leave_button()

func leave_button():
	button("Rời đội",25,453,430,45,leave)

func connect_now():
	net.connect_player(player_name.text)

func submit(op):
	if code.text.strip_edges().length()!=6: status("Nhập mã gồm 6 ký tự.",true)
	else: net.send({"op":op,"code":code.text.strip_edges().to_upper()})

func leave():
	if net.state.members.size()==1:
		net.disconnect_player()
		refresh()
	else: net.send({"op":"leave"})

func copy_code(value):
	DisplayServer.clipboard_set(value)
	status("Đã sao chép mã "+value)
