extends Node3D

# Radius at end of phase, seconds to prepare, seconds to move, damage/second.
const PHASES=[[475,75,70,1],[330,44,56,2],[215,36,48,3],[135,29,40,4],[75,23,31,5],[36,17,24,7],[14,12,17,10]]
const BLUE=Color("5ee7ff")
const PALE=Color("fff6d7")
const INK=Color("0b1d28e8")
var g
var center=Vector2.ZERO
var radius=850.0
var next_center=Vector2.ZERO
var next_radius=0.0
var start=Vector2.ZERO
var initial=850.0
var online_elapsed=0.0
var phase=0
var clock=0.0
var moving=false
var outside=false
var hurt_clock=0.0
var won=false
var wall=MeshInstance3D.new()
var rng=RandomNumberGenerator.new()
var expanded=false
var pins={}
const PIN_COLORS=[Color("5dffd5"),Color("fdd04b"),Color("ff8abe")]

func setup(game):
	g=game
	var ring=CylinderMesh.new()
	ring.top_radius=1.0
	ring.bottom_radius=1.0
	ring.radial_segments=160
	ring.height=140
	ring.cap_top=false
	ring.cap_bottom=false
	wall.mesh=ring
	wall.position.y=58
	wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material=ShaderMaterial.new()
	material.shader=Shader.new()
	material.shader.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
varying vec3 point;
void vertex(){ point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment(){
	float glow=pow(max(0.,sin(point.y*1.8-TIME*3.)),16.);
	float wave=sin(point.x*0.45+point.z*0.86 + sin(point.y*1.4+TIME*2.)*0.24);
	float streak=pow(max(0.,wave),54.);
	ALBEDO=vec3(0.08,0.58,1.)+vec3(0.36,0.33,0.0)*streak;
	ALPHA=(0.23+0.15*glow+0.42*streak)*(1.-smoothstep(60.,112.,point.y))*(1.-smoothstep(190.,450.,length(VERTEX)));
}"""
	wall.material_override=material
	add_child(wall)
	reset()

func reset():
	rng.randomize()
	radius=850
	center=Vector2.ZERO
	phase=0
	hurt_clock=0
	outside=false
	won=false
	expanded=false
	pins.clear()
	if g.online: sync_online(0.0)
	else: plan()
	refresh_wall()

func plan():
	start=center
	initial=radius
	next_radius=PHASES[phase][0]
	clock=PHASES[phase][1]
	moving=false
	for i in 30:
		var offset=Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.38,0.87)*minf(radius-next_radius,143)
		var point=start+offset
		if maxf(absf(point.x),absf(point.y))+next_radius>599: continue
		if absf(point.x-g.world.river(point.y))<32 or g.world.floor_at(point.x,point.y)<3.5: continue
		next_center=point
		return
	next_center=start

func refresh_wall():
	wall.visible=radius>0 and radius<849
	wall.position=Vector3(center.x,58,center.y)
	wall.scale=Vector3(maxf(radius,0.01),1,maxf(radius,0.01))

func player():
	return Vector2(g.body.position.x,g.body.position.z)

func sync_online(elapsed):
	if not g.online or elapsed<0: return
	online_elapsed=elapsed
	var rule=g.net.rule
	var cycle=rule.move+rule.rest
	var t=elapsed-rule.wait
	phase=clampi(floori((t+rule.rest)/cycle),0,rule.edges.size()-2)
	var local_time=t-phase*cycle
	var f=clampf(local_time/rule.move,0.0,1.0)
	start=Vector2(rule.centers[phase][0],rule.centers[phase][1])
	next_center=Vector2(rule.centers[phase+1][0],rule.centers[phase+1][1])
	initial=rule.edges[phase]
	next_radius=rule.edges[phase+1]
	center=start.lerp(next_center,f)
	radius=lerpf(initial,next_radius,f)
	moving=local_time>=0 and local_time<rule.move
	clock=-local_time if local_time<0 else maxf(0,rule.move-local_time)
	outside=radius<=0 or player().distance_to(center)>radius
	refresh_wall()

func update(dt):
	if won or g.hp<=0: return
	if g.online:
		var was_moving=moving
		sync_online(online_elapsed+dt)
		if moving and not was_moving: g.tell("VÒNG BO ĐANG THU")
		return
	clock=maxf(0,clock-dt)
	var spec=PHASES[phase]
	if moving:
		var f=1-clock/spec[2]
		center=start.lerp(next_center,f)
		radius=lerpf(initial,next_radius,f)
		refresh_wall()
	outside=player().distance_to(center)>radius
	if outside:
		hurt_clock+=dt
		while hurt_clock>=1 and g.hp>0:
			hurt_clock-=1
			g.hp=maxi(0,g.hp-spec[3])
			g.combat.player_flash=0.24
			if g.hp<=0: g.die()
	else: hurt_clock=0
	if clock>0 or g.hp<=0: return
	if not moving:
		moving=true
		clock=spec[2]
		g.tell("VÒNG BO ĐANG THU")
	elif phase+1<PHASES.size():
		phase+=1
		plan()
	elif not outside:
		won=true
		expanded=false
		g.gear.open=false
		g.hud.clear_drag()
		g.pause_game(true)

func map_rect():
	return Rect2(g.hud.size*0.5-Vector2(470,311),Vector2(622,622))

func map_input(event):
	if not (event is InputEventMouseButton and event.pressed): return
	var r=map_rect()
	if not r.has_point(event.position): return
	var pos=null
	if event.button_index==MOUSE_BUTTON_LEFT:
		var point=(event.position-r.get_center())/r.size.x
		point*=1200.0
		pos=[snappedf(point.x,0.1),snappedf(point.y,0.1)]
	elif event.button_index!=MOUSE_BUTTON_RIGHT: return
	if g.online: g.net.send({"op":"mark","at":pos})
	else: set_pin("solo","Bạn",pos)

func team_color(spawn):
	return PIN_COLORS[int(spawn)%PIN_COLORS.size()]

func set_pin(id,tag,at):
	if at==null:
		pins.erase(id)
	else:
		var color=PIN_COLORS[0]
		if g.online:
			for member in g.flight.roster:
				if member.id==id: color=team_color(member.spawn)
		pins[id]={"point":Vector2(at[0],at[1]),"tag":tag,"color":color}
		g.combat.sound("ping",-15)
	g.hud.queue_redraw()

func pin_icon(h,point,pin,s):
	h.draw_colored_polygon(PackedVector2Array([point,point+Vector2(-s,-s*1.65),point+Vector2(s,-s*1.65)]),pin.color)
	h.draw_circle(point+Vector2.UP*s*1.75,s,pin.color)
	h.draw_circle(point+Vector2.UP*s*1.75,s*0.47,INK)

func waypoints(h):
	for pin in pins.values():
		var at=g.world.at(pin.point.x,pin.point.y)+Vector3.UP*1.5
		var p=g.camera.unproject_position(at)
		if g.camera.is_position_behind(at):
			p=Vector2(h.width-75 if g.camera.to_local(at).x>0 else 75,h.cy)
		p=p.clamp(Vector2(75,132),Vector2(h.width-75,h.height-150))
		pin_icon(h,p,pin,8)
		h.txt("%s   %d m" % [pin.tag,roundi(pin.point.distance_to(player()))],p.x,p.y-30,14,pin.color,0.5,true,true)

func map_pos(v,r):
	return r.get_center()+v*(r.size.x/1200.0)

# At 188 px across, teammates a few metres apart share the same pixel.
# Keep the true position as the end of a short line when icons overlap.
func marker_position(point,bounds,occupied,size):
	var pos=point.clamp(bounds.position,bounds.end)
	for other in occupied:
		var gap=size+other.size
		if pos.distance_to(other.pos)>=gap: continue
		var angle=(point-other.pos).angle()
		for step in [0,1,-1,2,-2,3,-3,4,-4,5,-5,6]:
			var candidate=other.pos+Vector2.from_angle(angle+step*PI/6.0)*(gap+0.5)
			if not bounds.has_point(candidate): continue
			if occupied.all(func(m): return candidate.distance_to(m.pos)>=size+m.size):
				return candidate
	return pos

func teammate_markers(r,here):
	var markers=[]
	var occupied=[{"pos":here,"size":8}]
	for member in g.flight.roster:
		if int(member.side)!=g.net.side or member.id==g.net.state.id: continue
		var peer=g.net.peers.get(member.id)
		if not peer or not peer.friend or not peer.received: continue
		var at=g.flight.plane.position if peer.phase=="plane" else peer.position
		var point=map_pos(Vector2(at.x,at.z),r)
		var size=9 if peer.down else 6
		var pos=marker_position(point,r.grow(-size),occupied,size)
		occupied.append({"pos":pos,"size":size})
		markers.append({"point":point,"pos":pos,"color":team_color(member.spawn),"down":peer.down})
	return markers

func draw_teammates(h,r,here):
	for marker in teammate_markers(r,here):
		var pos=marker.pos
		if not pos.is_equal_approx(marker.point):
			h.draw_line(marker.point,pos,INK,3,true)
			h.draw_line(marker.point,pos,marker.color,1.5,true)
		if marker.down:
			h.draw_circle(pos,9,marker.color,true,-1,true)
			h.draw_circle(pos,7.5,INK,true,-1,true)
			h.box(pos.x-5,pos.y-1.5,10,3,h.RED)
			h.box(pos.x-1.5,pos.y-5,3,10,h.RED)
		else:
			h.draw_circle(pos,6,INK,true,-1,true)
			h.draw_circle(pos,4.5,marker.color,true,-1,true)

func draw_map(h,r,big):
	var scale_map=r.size.x/1200.0
	var w=g.world
	h.draw_texture_rect(w.overview,r,false)
	for j in range(1,6):
		var a=j*r.size.x/6
		h.box(r.position.x+a,r.position.y,1,r.size.y,Color("ffffff24"))
		h.box(r.position.x,r.position.y+a,r.size.x,1,Color("ffffff24"))
	for v in w.builds:
		var p=map_pos(v,r)
		var size=5 if big else 2
		h.box(p.x-size*0.5,p.y-size*0.5,size,size,Color("e2b36f"))
	if big:
		for site in w.SITES:
			var p=map_pos(Vector2(site[1],site[2]),r)
			h.txt(site[0],p.x,p.y-24,14,PALE,0.5,true,true)
	for i in w.receivers.size():
		if g.combat.detected_at[i]<=0: continue
		var sensor=w.receivers[i]
		var pos=map_pos(Vector2(sensor.x,sensor.z),r)
		h.draw_arc(pos,9 if big else 5,0,TAU,24,h.RED,2.4,true)
	if g.online:
		if g.flight.phase in ["waiting","plane"]:
			var from=map_pos(Vector2(g.flight.route_start.x,0),r)
			var to=map_pos(Vector2(g.flight.route_end.x,0),r)
			h.draw_dashed_line(from,to,h.GOLD,2,6)
			h.draw_colored_polygon(PackedVector2Array([to+Vector2(6,0),to+Vector2(-4,5),to+Vector2(-4,-5)]),h.GOLD)
	var here=map_pos(player(),r)
	var goal=map_pos(next_center,r)
	if radius>0 and player().distance_to(next_center)>next_radius:
		h.draw_dashed_line(here,goal,PALE,1.5,5)
	if radius>0 and radius<849:
		var a=map_pos(center,r)
		# Clip the current boundary to the map while the first phase moves.
		var last=a+Vector2.RIGHT*radius*scale_map
		for j in range(1,145):
			var pt=a+Vector2.from_angle(j*TAU/144.0)*radius*scale_map
			if r.has_point(pt) and r.has_point(last): h.draw_line(last,pt,BLUE,2.6,true)
			last=pt
	if next_radius>0: h.draw_arc(goal,next_radius*scale_map,0,TAU,144,PALE,1.8,true)
	elif radius>0: h.draw_circle(goal,2,PALE)
	var drop=g.gear.drop
	if drop.phase!="waiting":
		var p=map_pos(Vector2(drop.position.x,drop.position.z),r)
		h.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),h.RED)
		h.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),PALE,false,1)
	for pin in pins.values():
		var pt=map_pos(pin.point,r)
		pin_icon(h,pt,pin,8 if big else 4.5)
		if big: h.txt(pin.tag,pt.x,pt.y+16,13,pin.color,0.5,true,true)
	if g.online: draw_teammates(h,r,here)
	var dir=Vector2(-sin(g.yaw),-cos(g.yaw))
	h.draw_circle(here,6,INK)
	h.draw_colored_polygon(PackedVector2Array([here+dir*11,here-dir*5+dir.orthogonal()*5,here-dir*5-dir.orthogonal()*5]),h.GOLD)
	h.draw_rect(r,BLUE if radius>=849 else PALE,false,2 if radius>=849 else 1)

func draw(h):
	var x=h.width-234
	var target=ceili(maxf(0,player().distance_to(next_center)-next_radius))
	var t=ceili(clock)
	var time_text="%02d:%02d" % [floori(t/60.0),t%60]
	if outside:
		h.draw_rect(Rect2(0,0,h.width,h.height),Color("348aff21"))
		h.draw_rect(Rect2(2,2,h.width-4,h.height-4),BLUE,false,6)
		h.panel(h.cx-138,141,276,34,INK)
		h.txt("NGOÀI BO    −%d HP/s" % PHASES[phase][3],h.cx,164,16,BLUE,0.5)
	if expanded:
		h.box(0,0,h.width,h.height,Color("07151cb9"))
		var left=h.cx-486
		var top=h.cy-327
		h.panel(left,top,972,654,INK)
		draw_map(h,map_rect(),true)
		var tx=left+670
		h.txt("KHE GIÓ",tx,top+64,31,h.GOLD)
		h.txt("1,2 × 1,2 km    •    %d còn sống" % g.net.alive if g.online else "1,2 × 1,2 km    •    10 khu vực",tx,top+95,16,PALE)
		h.txt("VÒNG %d / %d" % [phase+1,PHASES.size()],tx,top+161,18,BLUE)
		h.txt(time_text,tx,top+215,42,PALE)
		h.txt("Toàn bản đồ an toàn" if radius>=849 else ("Bo đã khép" if radius<=0 else ("Đang thu bo" if moving else "Chờ thu bo")),tx,top+245,17,PALE)
		h.txt("Cách vùng mới    %d m" % target,tx,top+288,17,h.GOLD)
		h.txt("Ngoài bo    −%d HP/s" % PHASES[phase][3],tx,top+319,16,PALE)
		var keys=["Vị trí của bạn","Vòng hiện tại","Vòng kế tiếp","Hòm tiếp tế"]
		for i in keys.size():
			var y=top+385+i*38
			h.draw_circle(Vector2(tx+7,y-6),6,[h.GOLD,BLUE,PALE,h.RED][i])
			h.txt(keys[i],tx+27,y,16,PALE)
		h.txt("Chuột trái    Đặt ping",tx,top+543,16,h.TEAL)
		h.txt("Chuột phải   Xóa ping của bạn",tx,top+570,15,PALE)
		h.txt("M    Đóng bản đồ",tx,top+610,17,h.TEAL)
		return
	waypoints(h)
	h.panel(x,22,208,278,INK)
	draw_map(h,Rect2(x+10,32,188,188),false)
	if g.online and g.flight.phase in ["waiting","plane"]:
		h.txt("TUYẾN BAY    →",x+12,245,15,h.GOLD)
		h.txt("M   BẢN ĐỒ VÀ PING",x+12,278,14,h.TEAL)
		return
	h.txt("BO ĐÃ KHÉP" if radius<=0 else "BO %d   %s" % [phase+1,"THU" if moving else "CHỜ"],x+12,245,14,BLUE)
	h.txt(time_text,x+196,246,19,h.GOLD,1)
	h.txt("M   BẢN ĐỒ",x+12,278,13,PALE)
	h.txt("NGOÀI BO" if radius<=0 else ("%d m" % target if target>0 else "TRONG BO"),x+196,278,13,h.GOLD if target>0 else h.TEAL,1)
