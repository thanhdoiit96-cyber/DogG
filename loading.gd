extends Control

const BOOT=preload("res://brand/thumbnail.png")
const DROP=preload("res://brand/flight.png")
const LOGO=preload("res://brand/wordmark.svg")
const GOLD=Color("ffb51b")
const PAPER=Color("fff5dc")
var face=SystemFont.new()
var title=""
var detail=""
var progress=0.0
var fade

static func cover(canvas,texture):
	var screen=canvas.size
	var scale_factor=maxf(screen.x/texture.get_width(),screen.y/texture.get_height())
	var extent=texture.get_size()*scale_factor
	canvas.draw_texture_rect(texture,Rect2((screen-extent)/2,extent),false)

func _ready():
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.font_names=PackedStringArray(["Segoe UI","Arial"])
	face.font_weight=800
	z_index=100
	hide()

func begin(scene=""):
	if DisplayServer.get_name()=="headless": return
	if fade: fade.kill()
	title=scene
	modulate.a=1.0
	show()
	step(0.12,"Đang tải địa hình" if scene!="" else "Đang khởi động")

func step(amount,text):
	progress=amount
	detail=text
	queue_redraw()

func finish():
	if not visible: return
	step(1.0,"Sẵn sàng")
	fade=create_tween()
	fade.tween_interval(0.32)
	fade.tween_property(self,"modulate:a",0.0,0.24)
	fade.tween_callback(hide)

func _draw():
	if title=="":
		draw_rect(Rect2(Vector2.ZERO,size),Color("07171f"))
		var extent=BOOT.get_size()*minf(size.x/BOOT.get_width(),size.y/BOOT.get_height())
		draw_texture_rect(BOOT,Rect2((size-extent)/2,extent),false)
	else: cover(self,DROP)
	var y=size.y-60
	var shade=Color("04141cf5")
	var clear=Color("04141c00")
	draw_polygon(PackedVector2Array([Vector2(0,y-270),Vector2(size.x,y-270),size,Vector2(0,size.y)]),PackedColorArray([clear,clear,shade,shade]))
	var left=68
	if title!="":
		draw_texture_rect(LOGO,Rect2(left,y-232,200,68),false)
		draw_string(face,Vector2(left,y-99),title,HORIZONTAL_ALIGNMENT_LEFT,-1,48,PAPER)
		var tip="Giữ F cạnh đồng đội bị thương trong 6 giây để cứu họ."
		if title=="SÂN TẬP": tip="Nhấn Tab để thử súng và phụ kiện."
		elif title in ["KHE GIÓ","KHE GIÓ   /   CHƠI ĐƠN"]: tip="Nhấn M để xem bản đồ và kiểm tra vòng bo."
		draw_string(face,Vector2(left,y-61),tip,HORIZONTAL_ALIGNMENT_LEFT,-1,18,PAPER)
	draw_string(face,Vector2(left,y-16),detail.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,16,GOLD)
	draw_string(face,Vector2(left,y-16),"%d%%" % roundi(progress*100),HORIZONTAL_ALIGNMENT_RIGHT,size.x-left*2,18,PAPER)
	draw_rect(Rect2(left,y,size.x-left*2,5),Color("ffffff47"))
	draw_rect(Rect2(left,y,(size.x-left*2)*progress,5),GOLD)
