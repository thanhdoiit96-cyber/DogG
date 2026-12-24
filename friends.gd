extends Panel

const COUNT=5
var menu
var net
var data={}
var tab=0
var offset=0
var search
var confirm=""

func setup(lobby):
	menu=lobby
	net=menu.net
	size=Vector2(482,512)
	add_theme_stylebox_override("panel",menu.style(Color("10212cf7")))
	hide()

func receive(packet):
	if packet.invites.size()>data.get("invites",[]).size():
		tab=1
		offset=0
		menu.status(packet.invites.back().name+" mời bạn vào đội.")
	elif packet.incoming.size()>data.get("incoming",[]).size():
		menu.status("Có lời kết bạn mới trong mục Lời mời.")
	data=packet
	if tab==1 and data.invites.is_empty() and data.incoming.is_empty(): tab=0
	render()

func put(widget):
	widget.reparent(self,false)
	return widget

func caption(text,x,y,w,pt=15,color=Color.WHITE):
	return put(menu.label(text,x,y,w,pt,color))

func action(text,x,y,w,callback,primary=false):
	var b=put(menu.button(text,x,y,w,36,callback,primary))
	b.add_theme_font_size_override("font_size",14)
	return b

func change(index,start=0):
	tab=index
	offset=start
	confirm=""
	render()

func send_friend(kind,account):
	if kind=="remove" and confirm!=account:
		confirm=account
		render()
		return
	confirm=""
	net.send({"op":"friend","action":kind,"name":account})

func by_name(invite):
	var account=search.text.strip_edges()
	if account.length()<3:
		menu.status("Nhập tên tài khoản có ít nhất 3 ký tự.",true)
		search.grab_focus()
		return
	if invite: net.send({"op":"invite","name":account})
	else: send_friend("request",account)

func render():
	var s=net.state
	var draft=search.text if is_instance_valid(search) else ""
	var focus=is_instance_valid(search) and search.has_focus()
	for node in get_children():
		remove_child(node)
		node.queue_free()
	search=null
	if s.is_empty() or s.get("profile")==null:
		data={}
		tab=0
		offset=0
		confirm=""
		hide()
		return
	visible=s.room=="" and not menu.browsing and not menu.creating
	if not visible: return
	var friends=data.get("friends",[]).duplicate()
	var invites=data.get("invites",[])
	var incoming=data.get("incoming",[])
	var sent=data.get("sent",[])
	var active=friends.filter(func(f): return f.status!="offline").size()
	caption("BẠN BÈ",22,14,200,20,menu.WHITE)
	var count_label=caption("%d / %d trực tuyến" % [active,friends.size()],245,15,214,14,menu.MINT)
	count_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	search=put(menu.field("Tên tài khoản",22,57,204,16))
	search.add_theme_font_size_override("font_size",15)
	search.text=draft
	search.text_submitted.connect(func(_text): by_name(false))
	if focus:
		search.grab_focus()
		search.caret_column=draft.length()
	action("Kết bạn",234,57,104,by_name.bind(false),true).size.y=48
	var can_invite=s.leader and s.members.size()<3 and not s.busy and not s.queued
	var invite_by_name=action("Mời vào đội",346,57,114,by_name.bind(true))
	invite_by_name.size.y=48
	invite_by_name.disabled=not can_invite
	var titles=["Danh sách","Lời mời  (%d)" % (invites.size()+incoming.size()),"Đã gửi  (%d)" % sent.size()]
	for i in titles.size():
		var b=action(titles[i],22+148*i,121,142,change.bind(i))
		if i==tab:
			b.add_theme_stylebox_override("normal",menu.style(Color("206451")))
			b.add_theme_color_override("font_color",menu.MINT)
		elif i==1 and invites.size()+incoming.size()>0: b.add_theme_color_override("font_color",menu.GOLD)
	var rows=[]
	if tab==0:
		var rank={"online":0,"in_game":1,"offline":2}
		friends.sort_custom(func(a,b): return rank[a.status]<rank[b.status] if a.status!=b.status else a.name.naturalnocasecmp_to(b.name)<0)
		rows=friends
	elif tab==1:
		rows=invites+incoming.map(func(n): return {"name":n})
	else: rows=sent.map(func(n): return {"name":n})
	offset=clampi(offset,0,maxi(0,floori((rows.size()-1)/float(COUNT))*COUNT))
	if rows.is_empty():
		var empty=["Nhập tên tài khoản để kết bạn.","Chưa có lời mời mới.","Chưa gửi lời kết bạn nào."]
		var hint=caption(empty[tab],22,277,438,16,menu.GRAY)
		hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for i in mini(COUNT,rows.size()-offset):
		var row=rows[offset+i]
		var y=172+i*56
		caption(row.name,24,y-3,234,16,menu.WHITE)
		if tab==0:
			var tint={"online":menu.MINT,"in_game":menu.GOLD,"offline":menu.GRAY}[row.status]
			caption("●   "+{"online":"Online","in_game":"In-game","offline":"Offline"}[row.status],24,y+18,195,13,tint)
			var invited=data.invited.has(row.name)
			var invite=action("Đã mời" if invited else "Mời đội",265,y+4,96,func(): net.send({"op":"invite","name":row.name}))
			invite.disabled=invited or not can_invite or not row.invitable
			action("Xác nhận" if confirm==row.name else "Xóa",369,y+4,91,send_friend.bind("remove",row.name))
		elif tab==1:
			if row.has("id"):
				caption("Mời bạn vào đội",24,y+18,210,13,menu.GOLD)
				action("Vào đội",251,y+4,103,func(): net.send({"op":"inviteReply","id":row.id,"accept":true}),true)
				action("Từ chối",362,y+4,98,func(): net.send({"op":"inviteReply","id":row.id,"accept":false}))
			else:
				caption("Muốn kết bạn",24,y+18,210,13,menu.MINT)
				action("Đồng ý",251,y+4,103,send_friend.bind("accept",row.name),true)
				action("Từ chối",362,y+4,98,send_friend.bind("decline",row.name))
		else:
			caption("Chờ phản hồi",24,y+18,210,13,menu.GRAY)
			action("Thu hồi",348,y+4,112,send_friend.bind("cancel",row.name))
	if rows.size()>COUNT:
		action("Trước",22,459,92,change.bind(tab,offset-COUNT)).disabled=offset==0
		action("Sau",368,459,92,change.bind(tab,offset+COUNT)).disabled=offset+COUNT>=rows.size()
		var pages=caption("%d / %d" % [offset/COUNT+1,ceili(rows.size()/float(COUNT))],155,462,172,14,menu.GRAY)
		pages.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	else:
		caption("Lời mời vào đội có hiệu lực trong 60 giây." if s.leader else "Chỉ đội trưởng có thể mời người vào đội.",22,461,440,13,menu.GRAY)
