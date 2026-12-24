extends Control

const GOLD=Color("ffc15a")
const MINT=Color("6de4c7")
const WHITE=Color("fff7e5")
const GRAY=Color("afc4cb")
const INK=Color("10212c")
const TILE=Color("263e4b")
const ICON=preload("res://brand/dogg.svg")
const WORDMARK=preload("res://brand/wordmark.svg")
const BACKGROUND=preload("res://brand/valley.png")
var auto_pending=true
var g
var net
var page=Control.new()
var normal=SystemFont.new()
var bold=SystemFont.new()
var player_name
var code
var message
var secret
var auth="login"
var browsing=false
var creating=false
var selected_room=""
var rooms=[]
var offset=0
var room_panel=Control.new()
var friends=preload("res://friends.gd").new()
var chat_panel=Control.new()
var chat_room=""
var chat_log=RichTextLabel.new()
var chat_input
var chat_rows=[]
var action
var update_panel
var update_label
var update_button
var play_buttons=[]
var next_check=0
var music=AudioStreamPlayer.new()
var queue_elapsed=0.0
var queue_label

func music_volume():
	var gain=clampf(float(g.options.option("music",35))/100.0,0.0,1.0)
	music.volume_db=linear_to_db(maxf(0.00001,gain))
	music.stream_paused=gain==0

func setup(game):
	g=game
	net=g.net
	add_child(music)
	music.stream=preload("res://brand/khe-gio.ogg")
	music.play()
	music_volume()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	normal.font_names=PackedStringArray(["Segoe UI","Arial"])
	bold.font_names=normal.font_names
	bold.font_weight=800
	add_child(page)
	add_child(room_panel)
	add_child(friends)
	friends.setup(self)
	add_child(chat_panel)
	setup_chat()
	if Updates.enabled:
		print("Update controls initialized")
		setup_updates()
	Updates.lobby_ready.call_deferred()
	if Updates.enabled and Updates.state=="current" and not Engine.has_meta("return_team"): Updates.check()
	resized.connect(layout)
	layout()
	refresh()

func setup_updates():
	update_panel=Panel.new()
	update_panel.add_theme_stylebox_override("panel",style(Color("0b1b26ef")))
	add_child(update_panel)
	update_panel.size=Vector2(378,68)
	var title=label("DogG    /    v"+Updates.version(Updates.build),16,5,208,14,WHITE)
	update_label=label("",16,32,208,14,MINT,false)
	update_button=button("",224,13,140,42,update_action)
	for control in [title,update_label,update_button]:
		control.reparent(update_panel,false)
	Updates.changed.connect(update_status)
	update_status()

func can_play():
	if not Updates.enabled: return OS.has_feature("editor")
	return Updates.state=="current" and Updates.build==Updates.read_build()

func play_button(text,x,y,w,h,callback,primary=false):
	var b=button(text,x,y,w,h,callback,primary)
	play_buttons.append(b)
	b.disabled=not can_play()
	return b

func update_status():
	for b in play_buttons: b.disabled=not can_play()
	next_check=Time.get_ticks_msec()+60000
	if Updates.state in ["available","ready","error"] and (net.socket or net.reconnecting):
		net.disconnect_player()
		refresh()
	if message and net.state.is_empty():
		status("Tối đa 10 đội   •   30 người chơi" if can_play() else "Cần xác nhận bản mới nhất trước khi chơi.",not can_play())
	update_label.text=Updates.detail
	update_label.add_theme_color_override("font_color",GOLD if Updates.state in ["available","error"] else MINT)
	update_button.text={"available":"Cập nhật","ready":"Mở lại game","checking":"Đang kiểm tra","downloading":"Đang tải","error":"Thử lại"}.get(Updates.state,"Kiểm tra")
	update_button.disabled=Updates.state in ["checking","downloading"]
	update_button.add_theme_stylebox_override("normal",style(Color("206451") if Updates.state in ["available","ready"] else TILE))

func _process(_dt):
	if net.state.get("queued",false):
		queue_elapsed+=_dt
		if is_instance_valid(queue_label):
			queue_label.text="ĐANG TÌM ĐỐI THỦ…    %02d:%02d" % [floori(queue_elapsed/60.0),int(queue_elapsed)%60]
	else:
		queue_elapsed=0.0
	if auto_pending and can_play():
		auto_pending=false
		if not OS.has_feature("editor") or OS.get_environment("RED_MESA_LOCAL")=="1":
			net.auto_login()
	if update_panel and can_play() and net.state.is_empty() and not net.socket and not net.reconnecting and Time.get_ticks_msec()>next_check:
		Updates.check()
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
	if update_panel: update_panel.position=Vector2(size.x-408,size.y-98)
	page.position=Vector2(roundf((size.x-1366)*0.5)+70,roundf((size.y-768)*0.5)+45)
	chat_panel.position=page.position
	room_panel.position=page.position+Vector2(509,52)
	friends.position=page.position+Vector2(744,124)
	queue_redraw()

func _draw():
	var p=page.position
	preload("res://loading.gd").cover(self,BACKGROUND)
	var dark=Color("06101988")
	var clear=Color("06101900")
	var left=p.x+426
	var right=left+315
	draw_rect(Rect2(0,0,left,size.y),dark)
	draw_polygon(PackedVector2Array([Vector2(left,0),Vector2(right,0),Vector2(right,size.y),Vector2(left,size.y)]),PackedColorArray([dark,clear,clear,dark]))
	draw_texture_rect(ICON,Rect2(p+Vector2(0,-8),Vector2(86,86)),false)
	draw_texture_rect(WORDMARK,Rect2(p+Vector2(98,-9),Vector2(266,90)),false)
	draw_rect(Rect2(p+Vector2(0,96),Vector2(39,3)),GOLD)
	draw_string(bold,p+Vector2(52,103),"KHE GIÓ     /     SINH TỒN THEO ĐỘI",HORIZONTAL_ALIGNMENT_LEFT,-1,16,GOLD)
	draw_rect(Rect2(p+Vector2(0,124),Vector2(480,440)),Color("10212cf5"))
	draw_rect(Rect2(p+Vector2(0,124),Vector2(5,49)),MINT)
	draw_rect(Rect2(p+Vector2(0,590),Vector2(480,1)),Color("b7d0d453"))
	if browsing or net.state.get("room","")!="": return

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

func setup_chat():
	var title=label("CHAT PHÒNG",25,265,160,14,MINT)
	title.reparent(chat_panel,false)
	var hint=label("Chỉ hiển thị khi ở trong phòng",205,265,252,13,GRAY,false)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	hint.reparent(chat_panel,false)
	chat_panel.add_child(chat_log)
	chat_log.position=Vector2(25,298)
	chat_log.size=Vector2(430,143)
	chat_log.scroll_following=true
	chat_log.selection_enabled=true
	chat_log.add_theme_stylebox_override("normal",style(Color("0a1821")))
	chat_log.add_theme_font_override("normal_font",normal)
	chat_log.add_theme_font_override("bold_font",bold)
	chat_log.add_theme_font_size_override("normal_font_size",15)
	chat_log.add_theme_font_size_override("bold_font_size",15)
	chat_log.add_theme_color_override("default_color",WHITE)
	var send_button=button("Gửi",373,451,82,48,send_chat,true)
	send_button.reparent(chat_panel,false)

func reset_chat_input():
	# Replace the field so Undo cannot restore text from a previous room.
	if chat_input:
		chat_panel.remove_child(chat_input)
		chat_input.queue_free()
	chat_input=field("Nhập tin nhắn rồi nhấn Enter",25,451,339,160)
	chat_input.reparent(chat_panel,false)
	chat_input.add_theme_font_size_override("font_size",15)
	chat_input.text_submitted.connect(func(_text): send_chat())

func send_chat():
	var text=chat_input.text.strip_edges()
	if text=="" or net.reconnecting or chat_room=="": return
	net.send({"op":"chat","text":text})
	chat_input.clear()
	chat_input.grab_focus()
	status("Custom không cộng XP hoặc thành tích tài khoản.")

func chat_received(d):
	if chat_room=="" or d.room!=chat_room: return
	chat_rows.append(d)
	if chat_rows.size()>50: chat_rows.pop_front()
	chat_log.clear()
	for row in chat_rows:
		chat_log.push_color(GOLD if row.id==net.state.id else MINT)
		chat_log.push_bold()
		chat_log.add_text(("Bạn" if row.id==net.state.id else row.name)+"   ")
		chat_log.pop()
		chat_log.pop()
		chat_log.add_text(row.text+"\n")

func refresh():
	play_buttons.clear()
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	queue_redraw()
	var s=net.state
	if chat_room!=s.get("room",""):
		chat_room=s.get("room","")
		chat_rows.clear()
		reset_chat_input()
		chat_log.clear()
		chat_log.add_text("Chào mừng bạn! Hãy trao đổi để chọn đội và điểm đáp.")
	chat_panel.visible=chat_room!=""
	if s.is_empty() or s.room!="" or s.queued or not s.leader or s.busy:
		browsing=false
		creating=false
	render_rooms()
	if update_panel: update_panel.visible=s.is_empty() or not can_play()
	message=label("",25,513,432,14,MINT,false)
	friends.render()
	button("Cài đặt",0,595,156,39,g.options.settings)
	button("Lịch sử trận",166,595,156,39,func():
		g.options.history(player_name.text if net.state.is_empty() else net.nickname))
	label("v"+Updates.version(Updates.read_build()),349,600,124,15,GRAY)
	play_button("Chơi đơn",0,644,156,46,g.play_solo)
	play_button("Sân tập",166,644,156,46,func(): g.switch_scene(true,true))
	button("Thoát",332,644,148,46,func(): get_tree().quit())
	if s.is_empty():
		login_page()
		return
	if s.room!="":
		label("PHÒNG CUSTOM",25,137,240,20)
		button("MÃ   "+s.room+"   ⧉",272,134,183,37,func(): copy_code(s.room))
		label(("Có khóa" if s.locked else "Phòng mở")+"   •   Bấm chỗ trống bên phải để đổi đội.",25,174,435,14,GRAY,false)
		if s.host: play_button("BẮT ĐẦU",25,211,240,44,func(): net.send({"op":"start"}),true)
		else: label("Chờ chủ phòng bắt đầu trận.",25,217,247,15,MINT)
		if s.leader: button("Đóng phòng" if s.host else "Rời phòng",275,211,180,44,func(): net.send({"op":"cancel"}))
		else: button("Rời đội",275,211,180,44,leave)
		status("Custom không cộng XP hoặc thành tích tài khoản.")
		return
	if browsing or creating:
		custom_page()
		return
	label("ĐỘI   %d / 3" % s.members.size(),25,143,125,20)
	button("Mã đội   "+s.team+"   ⧉",229,139,226,37,func(): copy_code(s.team))
	var party=s.members.size()>1
	var ready=false
	for i in 3:
		var y=183+i*35
		if i<s.members.size():
			var member=s.members[i]
			var mine=member.id==s.id
			if mine: ready=member.get("ready",false)
			label(("%02d   " % (i+1))+member.name+("  • Bạn" if mine else ""),25,y,219,15,GOLD if i==0 else WHITE)
			if party and not s.queued and not s.busy:
				var ok=member.get("ready",false)
				label("Mất mạng" if member.get("offline",false) else ("Sẵn sàng" if ok else "Đang chờ"),246,y,92,13,MINT if ok else GRAY)
				if i>0 and s.leader:
					var give=button("Nhường",343,y,112,29,func(): net.send({"op":"promote","id":member.id}))
					give.add_theme_font_size_override("font_size",13)
					give.tooltip_text="Nhường đội trưởng cho "+member.name
					give.disabled=member.get("offline",false)
			if i==0: label("ĐỘI TRƯỞNG",345,y,110,13,GOLD)
		else: label("%02d   Chỗ trống" % (i+1),25,y,240,15,GRAY)
	if s.busy:
		label("Đồng đội vẫn đang trong trận.",25,318,420,20,GOLD)
		label("Giữ nguyên mã đội và chờ họ về sảnh.",25,356,425,16,GRAY,false)
		leave_button()
	elif s.queued:
		queue_label=label("ĐANG TÌM ĐỐI THỦ…    00:00",25,318,420,21,GOLD)
		label("Các đội khác có thể vào trước khi cất cánh.",25,356,425,16,GRAY,false)
		if s.leader: button("Hủy tìm",25,453,430,45,func(): net.send({"op":"cancel"}))
		else: leave_button()
	else:
		if party:
			button("Hủy sẵn sàng" if ready else "Sẵn sàng",25,299,260,48,func(): net.send({"op":"ready","ready":not ready}),not ready)
			button("Rời đội",295,299,160,48,leave)
		else:
			play_button("Tạo đội",25,299,104,48,func(): net.send({"op":"createTeam"}))
			code=field("Mã đội",137,299,102,6)
			code.add_theme_font_size_override("font_size",15)
			code.text_submitted.connect(func(_v): submit("join"))
			play_button("Vào đội",247,299,94,48,func(): submit("join"))
			button("Đăng xuất",349,299,106,48,leave)
		if s.leader:
			var can_queue=not party or s.get("allReady",false)
			var queue=play_button("TÌM TRẬN THƯỜNG" if can_queue else "CHỜ CẢ ĐỘI SẴN SÀNG",25,362,430,52,func(): net.send({"op":"queue"}),can_queue)
			queue.disabled=not can_queue or not can_play()
			play_button("Tạo custom",25,429,204,48,func(): custom(true))
			play_button("Danh sách phòng",239,429,216,48,func(): custom(false))
		else:
			label("Chờ đội trưởng tìm trận." if ready else "Bấm Sẵn sàng để cùng tìm trận.",25,373,430,18,GOLD)
			label("Khi đổi thành viên, cả đội cần xác nhận lại.",25,414,430,15,GRAY,false)
	if net.save_failed:
		status("Đã đăng nhập. Máy này không lưu được phiên.",true)
	elif s.profile!=null:
		status("%s    •    %d XP    •    %d thắng / %d trận" % [s.profile.name,s.profile.xp,s.profile.wins,s.profile.matches])
	else: status("Chơi khách   •   Đăng nhập để tích lũy XP.")

func login_page():
	label("VÀO KHE GIÓ",25,142,420,22)
	for i in 3:
		var mode=["login","register","guest"][i]
		var tab=button(["Đăng nhập","Đăng ký","Chơi khách"][i],25+i*146,192,138,39,change_mode.bind(mode))
		if mode==auth:
			tab.add_theme_stylebox_override("normal",style(Color("206451")))
			tab.add_theme_color_override("font_color",MINT)
	player_name=field("Tên hiển thị" if auth=="guest" else "Tên tài khoản",25,251,430,16)
	player_name.text=Engine.get_meta("nickname",g.options.cfg.get_value("local","last",""))
	if auth=="guest":
		label("Chơi nhanh, không tích lũy XP.",25,316,420,17,GRAY,false)
		player_name.text_submitted.connect(func(_value): connect_now())
	else:
		secret=field("Mật khẩu  •  8–96 ký tự",25,314,430,96)
		secret.secret=true
		if OS.get_name()=="Windows":
			var keep=place(CheckBox.new(),22,364,440,34,15,false)
			keep.text="Ghi nhớ đăng nhập trên máy này trong 30 ngày"
			keep.button_pressed=net.remember_login
			keep.add_theme_color_override("font_color",WHITE)
			keep.toggled.connect(func(on): net.remember_login=on)
		player_name.text_submitted.connect(func(_value): secret.grab_focus())
		secret.text_submitted.connect(func(_value): connect_now())
	var titles={"guest":"VÀO SẢNH","login":"ĐĂNG NHẬP","register":"TẠO TÀI KHOẢN"}
	action=play_button(titles[auth],25,407,430,54,connect_now,true)
	label("Tên gồm 3–16 ký tự A–Z, 0–9 hoặc dấu gạch dưới." if auth!="guest" else "Bấm Đăng ký để lưu thành tích đấu thường.",25,473,430,15,GRAY,false)
	status("Tối đa 10 đội   •   30 người chơi" if can_play() else "Cần xác nhận bản mới nhất trước khi chơi.",not can_play())

func change_mode(mode):
	if net.socket: return
	if is_instance_valid(player_name): Engine.set_meta("nickname",player_name.text)
	auth=mode
	refresh()

func connect_now():
	if not can_play() or net.socket: return
	var value=""
	if auth!="guest":
		value=secret.text
		if value.length()<8 or player_name.text.strip_edges().length()<3:
			status("Tên cần ít nhất 3 ký tự, mật khẩu cần ít nhất 8.",true)
			return
		secret.clear()
	net.connect_player(player_name.text,auth,value)

func custom(create):
	creating=create
	browsing=not create
	offset=0
	rooms=[]
	selected_room=""
	refresh()
	if browsing: net.send({"op":"rooms"})

func custom_page():
	label("TẠO PHÒNG CUSTOM" if creating else "VÀO PHÒNG CUSTOM",25,145,430,22)
	label("Không cộng XP hoặc thành tích đấu thường.",25,182,430,15,GRAY,false)
	if creating:
		label("Phòng hiển thị trong danh sách công khai.",25,239,430,16,WHITE,false)
	else:
		code=field("Chọn phòng hoặc nhập mã",25,225,430,6)
		code.text=selected_room
	secret=field("Mật khẩu phòng  •  Có thể để trống",25,292,430,32)
	secret.secret=true
	secret.text_submitted.connect(func(_value): submit_room())
	play_button("TẠO PHÒNG" if creating else "VÀO PHÒNG",25,361,430,56,submit_room,true)
	button("Quay lại",25,439,430,45,func():
		if browsing: net.send({"op":"rooms","watch":false})
		browsing=false
		creating=false
		refresh())
	status("Chia tối đa 30 người vào 10 đội." if creating else "Bấm một phòng trong danh sách để chọn.")

func submit_room():
	if not can_play(): return
	if creating: net.send({"op":"create","password":secret.text})
	else: submit("enter")
	secret.clear()

func submit(op):
	if not can_play(): return
	if code.text.strip_edges().length()!=6:
		status("Nhập mã gồm 6 ký tự.",true)
		return
	var packet={"op":op,"code":code.text.strip_edges().to_upper()}
	if op=="enter" and browsing: packet.password=secret.text
	net.send(packet)

func leave_button():
	button("Rời đội",25,453,430,45,leave)

func leave():
	if net.state.members.size()==1:
		net.disconnect_player(net.state.get("profile")!=null)
		refresh()
	else: net.send({"op":"leave"})

func copy_code(value):
	DisplayServer.clipboard_set(value)
	status("Đã sao chép mã "+value)

func rooms_received(data):
	if not browsing: return
	rooms=data
	render_rooms()

func choose_room(row):
	selected_room=row.code
	code.text=row.code
	secret.clear()
	if row.locked:
		secret.grab_focus()
		status("Nhập mật khẩu phòng "+row.code+".")
	else: submit_room()

func room_button(title,x,y,w,h,callback):
	var b=button(title,x,y,w,h,callback)
	b.reparent(room_panel,false)
	b.clip_text=true
	return b

func room_label(title,x,y,w,pt=16,tint=WHITE):
	var l=label(title,x,y,w,pt,tint)
	l.reparent(room_panel,false)

func render_rooms():
	for node in room_panel.get_children():
		room_panel.remove_child(node)
		node.queue_free()
	var s=net.state
	if s.is_empty() or (not browsing and s.room==""): return
	var bg=Panel.new()
	room_panel.add_child(bg)
	bg.add_theme_stylebox_override("panel",style(Color("0c1e29f9")))
	bg.size=Vector2(716,614)
	if browsing: render_list()
	else: render_seats(s)

func paginate(delta):
	offset+=delta
	render_rooms()

func render_list():
	room_label("DANH SÁCH PHÒNG",22,18,425,21)
	room_button("Làm mới",552,15,143,38,func(): net.send({"op":"rooms"}))
	for pair in [["MÃ PHÒNG",22],["CHỦ PHÒNG",141],["SỐ NGƯỜI",365],["BẢO MẬT",480]]:
		room_label(pair[0],pair[1],68,125,13,MINT)
	offset=clampi(offset,0,maxi(0,floori((rooms.size()-1)/8.0)*8))
	if rooms.is_empty(): room_label("Chưa có phòng. Hãy tạo phòng đầu tiên.",54,238,610,19,GRAY)
	for i in mini(8,rooms.size()-offset):
		var row=rooms[i+offset]
		var y=107+i*55
		room_label(row.code,22,y,108,17,GOLD)
		room_label(row.host,141,y,212)
		room_label("%d / %d" % [row.count,row.max],365,y,102)
		room_label("Có khóa" if row.locked else "Mở",480,y,104,15,GRAY)
		var full=row.count>=row.max
		var b=room_button("Đầy" if full else "Vào",596,y-4,99,38,choose_room.bind(row))
		b.disabled=full
	if offset>0: room_button("Trang trước",20,553,157,40,paginate.bind(-8))
	if offset+8<rooms.size(): room_button("Trang sau",538,553,157,40,paginate.bind(8))
	room_label("%d phòng" % rooms.size(),314,561,149,15,GRAY)

func render_seats(s):
	var count=30-s.slots.count(null)
	room_label("CHỌN ĐỘI    /    "+s.room,21,10,450,20)
	room_label("%d / 30   NGƯỜI" % count,534,10,166,17,GOLD)
	for side in 10:
		var x=17+345*(side/5)
		var y=47+(side%5)*112
		var group=s.slots.slice(side*3,side*3+3)
		room_label("ĐỘI %02d    •    %d / 3" % [side+1,3-group.count(null)],x,y,315,14,MINT)
		for j in 3:
			var slot=side*3+j
			var member=group[j]
			var row_y=y+27+j*27
			if member==null:
				var b=room_button("+    Vào vị trí trống",x,row_y,335,25,choose_seat.bind(slot))
				b.add_theme_font_size_override("font_size",13)
				b.add_theme_color_override("font_color",GRAY)
			else:
				var mine=member.id==s.id
				var same_team=s.members.any(func(m): return m.id==member.id)
				var transfer=s.host and not mine and (same_team or member.get("leader",false))
				room_label("   "+member.name+("    •    Bạn" if mine else ""),x,row_y-3,220 if transfer else 328,15,GOLD if mine else WHITE)
				if transfer:
					var give=room_button("Nhường chủ",x+221,row_y,112,25,func(): net.send({"op":"transfer","id":member.id}))
					give.add_theme_font_size_override("font_size",12)

func choose_seat(index):
	net.send({"op":"seat","index":index})
