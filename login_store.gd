extends RefCounted

# DPAPI binds a saved ticket to the current Windows user. Only base64 crosses
# the process pipe. No password or ticket is passed as a command line argument.
const SCRIPT="""$ErrorActionPreference='Stop'
try {
 Add-Type -AssemblyName System.Security
 $data=[Convert]::FromBase64String([Console]::ReadLine())
 $bytes=[System.Security.Cryptography.ProtectedData]::%s($data,$null,[System.Security.Cryptography.DataProtectionScope]::CurrentUser)
 [Console]::WriteLine([Convert]::ToBase64String($bytes))
} catch { [Console]::WriteLine('') }"""

static func path():
	return "user://local-login.bin" if OS.has_feature("editor") and OS.get_environment("RED_MESA_LOCAL")=="1" else "user://login.bin"

static func dpapi(data,protect):
	if OS.get_name()!="Windows" or data.is_empty() or data.size()>4096: return PackedByteArray()
	var ps=OS.get_environment("SystemRoot")+"/System32/WindowsPowerShell/v1.0/powershell.exe"
	var script=SCRIPT % ("Protect" if protect else "Unprotect")
	var proc=OS.execute_with_pipe(ps,["-NoProfile","-NoLogo","-NonInteractive","-Command",script])
	if not proc.has("stdio"): return PackedByteArray()
	var pipe=proc.stdio
	pipe.store_line(Marshalls.raw_to_base64(data))
	pipe.flush()
	var line=pipe.get_line().strip_edges()
	pipe.close()
	return Marshalls.base64_to_raw(line) if line!="" else PackedByteArray()

static func clear():
	if FileAccess.file_exists(path()): DirAccess.remove_absolute(path())

static func save(account,ticket):
	var encrypted=dpapi(JSON.stringify([account,ticket]).to_utf8_buffer(),true)
	if encrypted.is_empty(): return false
	var file=FileAccess.open(path(),FileAccess.WRITE)
	if not file: return false
	var ok=file.store_buffer(encrypted)
	file.close()
	return ok

static func read():
	if not FileAccess.file_exists(path()): return []
	var file=FileAccess.open(path(),FileAccess.READ)
	if not file: return []
	var data=file.get_buffer(mini(4097,file.get_length()))
	file.close()
	var value=JSON.parse_string(dpapi(data,false).get_string_from_utf8())
	if value is Array and value.size()==2 and value[0] is String and value[1] is String and value[1].length()==72:
		return value
	clear()
	return []
