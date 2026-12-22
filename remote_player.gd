extends CharacterBody3D

# Reuse the same skeleton and weapon mounts as the local character.
class Loadout:
	var armor={}
	var mounts=[{},{},{}]
	var guns=["gun0","gun1","gun2"]
	var models=preload("res://field_kit.gd").new()
	func family(index):
		return index

var body
var rig=preload("res://guard.gd").new()
var kit=Loadout.new()
var camera=Node3D.new()
var goal=Vector3.ZERO
var facing=0.0
var crouch=0.0
var prone=0.0
var ads=0.0
var pitch=0.0
var kick=0.0
var lean=0.0
var sprint_blend=0.0
var steady=false
var first_person=false
var sight_blend=0.0
var hold_throw=0.0
var task=""
var cooking=0.0
var pin_out=false
var released=false
var friend=false
var tag=""
var weapon=""
var hp=100
var down=false
var boxes=[]
var received=false
var phase="waiting"
var canopy
var swing=0.0
var peer_id=""

func setup(g,member,ally):
	body=self
	peer_id=member.id
	tag=member.name
	friend=ally
	collision_layer=0
	collision_mask=0
	add_child(camera)
	add_child(rig)
	rig.remote=true
	rig.setup(g.world,camera,kit)
	show_weapon("melee")
	camera.visible=false
	visible=false
	if friend: return
	for i in 3:
		var box=g.world.solid(Vector3.ZERO,Vector3.ONE)
		box.reparent(self,false)
		box.collision_layer=0
		box.set_meta("peer",peer_id)
		box.set_meta("zone",i)
		boxes.append(box)

func show_weapon(key):
	if key==weapon: return
	weapon=key
	var index=kit.models.HELD.find(key)
	if key in kit.models.MELEE:
		index=5
		kit.models.choices.melee=kit.models.MELEE.find(key)
	elif key in preload("res://weapons.gd").PROFILE:
		index=preload("res://weapons.gd").family(key)
		kit.guns[index]=key
	rig.selected=-1
	rig.equip(index)

func set_phase(next):
	if phase==next: return
	phase=next
	visible=phase!="plane" and received
	rig.parachuting=phase=="chute"
	if rig.parachuting and not canopy:
		canopy=preload("res://insertion.gd").make_canopy(self,rig.world)
	elif not rig.parachuting and canopy:
		canopy.queue_free()
		canopy=null
	for box in boxes: box.collision_layer=2 if phase=="ground" else 0

func snapshot(at,d):
	var changed=phase!=d.phase
	set_phase(d.phase)
	goal=at
	facing=d.pose[0]
	pitch=d.pose[1]
	crouch=clampf(d.pose[2],0,1)
	prone=clampf(d.pose[3],0,1)
	ads=clampf(d.pose[4],0,1)
	hp=int(d.pose[5])
	show_weapon(d.weapon)
	if d.has("armor") and d.armor!=kit.armor:
		kit.armor=d.armor
		rig.refresh()
	if not received or changed:
		position=goal
		rotation.y=facing
		received=true
		visible=phase!="plane"

func eye_height():
	return 1.68-0.433*crouch-1.238*prone

func action_fraction():
	return 1.0-swing/0.56 if swing>0 else 0.0

func advance(dt):
	if not received or phase=="plane": return
	var prev=position
	position=position.lerp(goal,1-exp(-dt*19))
	velocity=(position-prev)/dt
	rotation.y=lerp_angle(rotation.y,facing,1-exp(-dt*23))
	kick=move_toward(kick,0,dt*0.48)
	swing=maxf(0,swing-dt)
	task="melee" if swing>0 else ""
	sprint_blend=clampf((velocity.length()-4.3)/3.0,0,1)
	if not boxes.is_empty():
		var h=eye_height()
		var chest=0.96-0.28*crouch-0.65*prone
		boxes[0].position=Vector3(0,h,-0.08-0.42*prone)
		boxes[1].position=Vector3(0,chest,0)
		boxes[2].position=Vector3(0,0.3-0.12*crouch,0.78*prone)
		boxes[0].get_child(0).shape.size=Vector3(0.33,0.39,0.35)
		boxes[1].get_child(0).shape.size=Vector3(0.58,0.98-0.27*crouch-0.51*prone,0.38+0.52*prone)
		boxes[2].get_child(0).shape.size=Vector3(0.45,0.60-0.22*crouch-0.23*prone,0.34+0.52*prone)
	rig.pose(self,dt)
	if down or phase=="waiting": rig.gun.visible=false
