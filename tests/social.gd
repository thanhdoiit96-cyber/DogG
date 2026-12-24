extends SceneTree

# Two editor clients against an isolated local Worker. Pass role (0/1) and a shared suffix.
var g
var net
var menu
var panel
var role
var suffix

func _initialize():
	run.call_deferred()

func click(parent,title):
	for b in parent.get_children():
		if b is Button and b.text==title:
			assert(not b.disabled,title+" is disabled")
			print(role," clicked ",title)
			b.pressed.emit()
			return
	assert(false,"Missing button "+title)

# A second invitation can arrive in the same frame as the decline. Wait
# until the receiving client has rendered the cleared list before resending.
func signal_step(path):
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.close()

func snap(label):
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.tools/"+label+".png")

func run():
	if not OS.has_feature("editor") or OS.get_environment("RED_MESA_LOCAL")!="1":
		quit(5)
		return
	create_timer(75).timeout.connect(func(): quit(2))
	var args=OS.get_cmdline_user_args()
	role=int(args[0])
	suffix=args[1]
	var marker="res://.tools/social-"+suffix+".tmp"
	change_scene_to_file("res://range.tscn")
	await scene_changed
	g=current_scene
	net=g.net
	menu=net.menu
	panel=menu.friends
	assert(menu.music.playing and menu.music.stream.loop and menu.music.stream.get_length()>90)
	g.options.save_option("music",0)
	assert(menu.music.stream_paused)
	g.options.save_option("music",35)
	assert(not menu.music.stream_paused)
	net.remember_login=false
	menu.change_mode("register")
	menu.player_name.text=("An" if role==0 else "Mai")+suffix
	menu.secret.text=Crypto.new().generate_random_bytes(16).hex_encode()
	menu.action.pressed.emit()
	while panel.data.is_empty(): await process_frame
	assert(panel.visible and net.state.profile!=null)
	print("Music, sign in and contacts OK ",role)
	if role==0:
		var original=net.state.team
		click(menu.page,"Tạo đội")
		while net.state.team==original: await process_frame
		while not FileAccess.file_exists(marker): await process_frame
		panel.search.text="Mai"+suffix
		click(panel,"Kết bạn")
		while panel.data.sent.is_empty(): await process_frame
		while not panel.data.sent.is_empty(): await process_frame
		while not FileAccess.file_exists(marker+".friend"): await process_frame
		click(panel,"Kết bạn")
		while panel.data.friends.is_empty(): await process_frame
		assert(panel.data.friends[0].status=="online")
		click(panel,"Mời đội")
		while not menu.message.text.contains("đã từ chối"): await process_frame
		while not FileAccess.file_exists(marker+".party"): await process_frame
		click(panel,"Mời đội")
		while net.state.members.size()<2: await process_frame
		click(menu.page,"Nhường")
		while net.state.leader: await process_frame
	else:
		signal_step(marker)
		while panel.data.incoming.is_empty(): await process_frame
		click(panel,"Lời mời  (1)")
		await create_timer(0.4).timeout
		click(panel,"Từ chối")
		while not panel.data.incoming.is_empty(): await process_frame
		signal_step(marker+".friend")
		while panel.data.incoming.is_empty(): await process_frame
		click(panel,"Lời mời  (1)")
		click(panel,"Đồng ý")
		while panel.data.invites.is_empty(): await process_frame
		await snap("social-invite")
		click(panel,"Từ chối")
		while not panel.data.invites.is_empty(): await process_frame
		signal_step(marker+".party")
		while panel.data.invites.is_empty(): await process_frame
		click(panel,"Vào đội")
		while net.state.members.size()<2 or not net.state.leader: await process_frame
	print("Friend request, decline, invite, join and promote OK ",role)
	click(menu.page,"Sẵn sàng")
	while not net.state.allReady: await process_frame
	if role==1:
		await snap("social-ready")
		click(menu.page,"TÌM TRẬN THƯỜNG")
	while not net.state.queued: await process_frame
	if role==1:
		await create_timer(0.5).timeout
		click(menu.page,"Hủy tìm")
	while net.state.queued: await process_frame
	assert(not net.state.allReady)
	if role==0: click(menu.page,"Rời đội")
	while net.state.members.size()!=1: await process_frame
	if role==0: click(menu.page,"Đăng xuất")
	else:
		while panel.data.friends[0].status!="offline": await process_frame
		await snap("social-offline")
	print("Ready, queue, cancel, leave and presence OK ",role)
	quit()
