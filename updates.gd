extends Node

# Autoload before game.gd preloads the scene, models and other scripts.
const ORIGIN="https://red-mesa-updates.thanhdoi-it96.workers.dev/"
const FOLDER="user://updates-g47/"
const CURRENT=FOLDER+"current.json"
const NEXT=FOLDER+"next.json"
const LIMIT=24*1024*1024

signal changed
var build=0
var state="idle"
var detail=""
var key=CryptoKey.new()
var manifest=""
var release={}
var request:HTTPRequest
var trial=""
var enabled=false

func _init():
	build=read_build()
	enabled=not OS.has_feature("editor") and OS.get_name()=="Windows"
	if not enabled: return
	if not load_key():
		enabled=false
		return
	if "--safe-mode" in OS.get_cmdline_user_args(): return
	var installed=validated_file(CURRENT)
	var candidate=FileAccess.get_file_as_string(NEXT) if FileAccess.file_exists(NEXT) else ""
	var pending=validated_text(candidate)
	var minimum=maxi(build,installed.get("build",0))
	if not pending.is_empty() and pending.build>minimum:
		# Consume before mounting. A crash before the lobby loads leaves CURRENT intact.
		if DirAccess.remove_absolute(NEXT)==OK and mount_pack(pending):
			trial=candidate
			return
	if not installed.is_empty() and installed.build>build:
		mount_pack(installed)

func read_build():
	return int(FileAccess.get_file_as_string("res://release.txt").strip_edges())

func load_key():
	return key.load_from_string(FileAccess.get_file_as_string("res://update_key.pem"),true)==OK

func version(number):
	return "%d.%d.%d" % [floori(number/10000.0),floori(number/100.0)%100,number%100]

func digest(bytes):
	var ctx=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()

func verify(text):
	if text.length()>4096: return {}
	var envelope=JSON.parse_string(text)
	if not envelope is Dictionary: return {}
	var payload=envelope.get("payload")
	var signature=envelope.get("signature")
	if not payload is String or not signature is String: return {}
	var sig=Marshalls.base64_to_raw(signature)
	if sig.size()!=384 or not Crypto.new().verify(HashingContext.HASH_SHA256,digest(payload.to_utf8_buffer()),sig,key): return {}
	var data=JSON.parse_string(payload)
	if not data is Dictionary or data.get("channel")!="windows-g47-1": return {}
	var hash=data.get("sha256","")
	if not hash is String or hash.length()!=64 or not hash.is_valid_hex_number(): return {}
	var bytes=int(data.get("size",0))
	var number=int(data.get("build",0))
	if bytes<=0 or bytes>LIMIT or number<10000: return {}
	return {"sha256":hash,"build":number,"bytes":bytes}

func pack_path(data):
	return FOLDER+data.sha256+".pck"

func validated_file(path):
	if not FileAccess.file_exists(path): return {}
	return validated_text(FileAccess.get_file_as_string(path))

func validated_text(text):
	if text=="": return {}
	var data=verify(text)
	if data.is_empty() or data.build<=build: return {}
	var file=FileAccess.open(pack_path(data),FileAccess.READ)
	if not file or file.get_length()!=data.bytes: return {}
	file.close()
	return data if FileAccess.get_sha256(pack_path(data))==data.sha256 else {}

func mount_pack(data):
	if not ProjectSettings.load_resource_pack(pack_path(data),true): return false
	build=read_build()
	print("Mounted signed update ",version(build))
	return build==data.build

func write_file(path,bytes):
	var tmp=path+"."+str(OS.get_process_id())+".tmp"
	var f=FileAccess.open(tmp,FileAccess.WRITE)
	if not f: return false
	f.store_buffer(bytes)
	f.close()
	if FileAccess.get_sha256(tmp)==digest(bytes).hex_encode() and DirAccess.rename_absolute(tmp,path)==OK:
		return true
	DirAccess.remove_absolute(tmp)
	return false

func lobby_ready():
	print("Red Mesa lobby ",version(read_build()))
	if not enabled: return
	if trial!="":
		if write_file(CURRENT,trial.to_utf8_buffer()):
			var keep=pack_path(verify(trial))
			for file in DirAccess.get_files_at(FOLDER):
				if file.ends_with(".pck") and file.length()==68 and file.get_basename().is_valid_hex_number() and FOLDER+file!=keep:
					DirAccess.remove_absolute(FOLDER+file)
			trial=""
		else:
			set_status("error","Lỗi lưu cập nhật")
			return
	if state=="idle": check()

func set_status(value,text):
	state=value
	detail=text
	print("Update: ",state," ",text)
	changed.emit()

func fetch(path,max_bytes,callback):
	request=HTTPRequest.new()
	request.timeout=10 if max_bytes==4096 else 90
	request.body_size_limit=max_bytes
	request.max_redirects=0
	request.accept_gzip=false
	add_child(request)
	request.request_completed.connect(callback,CONNECT_ONE_SHOT)
	if request.request(ORIGIN+path)!=OK:
		request.queue_free()
		set_status("error","Không có kết nối")

func check():
	if not enabled or state in ["checking","downloading","ready"]: return
	set_status("checking","Đang kiểm tra…")
	fetch("latest.json",4096,checked)

func checked(result,code,_headers,body):
	request.queue_free()
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
		set_status("error","Chưa kiểm tra được")
		return
	manifest=body.get_string_from_utf8()
	release=verify(manifest)
	if release.is_empty():
		set_status("error","Chữ ký không hợp lệ")
	elif release.build<=build:
		set_status("current","Đã mới nhất")
	else:
		set_status("available","v%s  •  %.1f MB" % [version(release.build),release.bytes/1000000.0])

func download():
	if state!="available": return
	set_status("downloading","Đang tải…")
	fetch(release.sha256+".pck",release.bytes,downloaded)

func downloaded(result,code,_headers,body):
	request.queue_free()
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
		set_status("error","Tải bị gián đoạn")
	elif not stage(body):
		set_status("error","Không lưu được gói")
	else:
		set_status("ready","Sẵn sàng v"+version(release.build))

func stage(bytes):
	var signed_data=verify(manifest)
	if signed_data.is_empty() or signed_data.build<=build: return false
	if bytes.size()!=signed_data.bytes or digest(bytes).hex_encode()!=signed_data.sha256: return false
	if DirAccess.make_dir_recursive_absolute(FOLDER)!=OK: return false
	if not write_file(pack_path(signed_data),bytes): return false
	return write_file(NEXT,manifest.to_utf8_buffer())

func restart():
	if state!="ready": return
	OS.set_restart_on_exit(true)
	get_tree().quit()
