## Real Android side of the updater install (JNI through Godot's AndroidRuntime/JavaClassWrapper).
## Every method returns an error string ("" = ok) or a value, never throws and never blocks forever.
## Tests use a fake subclass (tests/unit/test_android_install.gd) so the state machine runs on the desktop.
## Why MediaStore: the prebuilt export template ships NO FileProvider (docs/design/UPDATER.md, 'Android install
## path'), and the APK in user:// is private (the installer cannot read it, file:// is blocked since API 24).
## A MediaStore.Downloads row gives a public content:// URI the installer can read, with no manifest change.
class_name AndroidInstallBridge
extends RefCounted

const MIME_APK: String = "application/vnd.android.package-archive"
const DOWNLOADS_URI: String = "content://media/external/downloads"
const REL_DIR: String = "Download/OMF2100"
const CHUNK_BYTES: int = 262144
const FLAG_GRANT_READ: int = 1
const FLAG_NEW_TASK: int = 0x10000000

var last_error: String = ""


func _ctx() -> Object:
	if not Engine.has_singleton("AndroidRuntime"):
		last_error = "no AndroidRuntime singleton"
		return null
	var rt: Object = Engine.get_singleton("AndroidRuntime")
	if rt == null:
		last_error = "AndroidRuntime is null"
		return null
	var ctx: Object = rt.getApplicationContext()
	if ctx == null:
		last_error = "no application context"
	return ctx


## Text of the last Java exception when the engine exposes it, else "".
func _exc() -> String:
	if JavaClassWrapper.has_method("get_exception"):
		var e: Object = JavaClassWrapper.call("get_exception")
		if e != null:
			return str(e.call("toString"))
	return ""


func sdk_int() -> int:
	var v: Object = JavaClassWrapper.wrap("android.os.Build$VERSION")
	if v != null:
		var n: Variant = v.get("SDK_INT")
		if n != null and int(n) > 0:
			return int(n)
	return maxi(OS.get_version().get_slice(".", 0).to_int(), 0) + 19 # Android 10 = API 29


func package_id() -> String:
	var ctx: Object = _ctx()
	return "" if ctx == null else str(ctx.getPackageName())


## PackageManager.canRequestPackageInstalls() (API 26+; older versions use a global setting: true).
func can_install() -> bool:
	if sdk_int() < 26:
		print("[updater] android: API < 26, no per-app install permission")
		return true
	var ctx: Object = _ctx()
	if ctx == null:
		print("[updater] android: can_install -> false (%s)" % last_error)
		return false
	var pm: Object = ctx.getPackageManager()
	if pm == null:
		last_error = "no PackageManager"
		return false
	var ok: Variant = pm.canRequestPackageInstalls()
	print("[updater] android: canRequestPackageInstalls = %s" % str(ok))
	return ok != null and bool(ok)


## Activity when the engine exposes one (settings screens start more reliably from it), else the app context.
func _launcher() -> Object:
	if Engine.has_singleton("AndroidRuntime"):
		var rt: Object = Engine.get_singleton("AndroidRuntime")
		if rt != null and rt.has_method("getActivity"):
			var act: Object = rt.getActivity()
			if act != null:
				return act
	return _ctx()


## One settings intent: no-arg constructor + setAction (the String constructor is ambiguous in the JNI wrapper),
## optional package: data. Returns "" when startActivity did not raise.
func _try_intent(action: String, pkg: String) -> String:
	var who: Object = _launcher()
	if who == null:
		return last_error
	var intent: Object = JavaClassWrapper.wrap("android.content.Intent").new()
	if intent == null:
		return "cannot build the intent " + _exc()
	intent.setAction(action)
	if pkg != "":
		var uri: Object = JavaClassWrapper.wrap("android.net.Uri").parse("package:" + pkg)
		if uri == null:
			return "cannot parse the package uri " + _exc()
		intent.setData(uri)
	intent.addFlags(FLAG_NEW_TASK)
	who.startActivity(intent)
	return _exc()


## Opens "Install unknown apps" for this app; falls back to the global list, then to the app info page.
func open_settings() -> String:
	var pkg: String = package_id()
	if pkg == "":
		return last_error if last_error != "" else "no package id"
	var tries: Array = [
		["android.settings.MANAGE_UNKNOWN_APP_SOURCES", pkg],
		["android.settings.MANAGE_UNKNOWN_APP_SOURCES", ""],
		["android.settings.APPLICATION_DETAILS_SETTINGS", pkg],
		["android.settings.SECURITY_SETTINGS", ""],
	]
	var errs: PackedStringArray = []
	for t in tries:
		var err: String = _try_intent(str(t[0]), str(t[1]))
		print("[updater] android: settings intent %s (%s) -> %s" % [t[0], t[1], "ok" if err == "" else err])
		if err == "":
			return ""
		errs.append(err)
	return " | ".join(errs)


## Copies the APK into Downloads/OMF2100 through MediaStore and fires ACTION_VIEW with the content URI.
func start_install(path: String) -> String:
	var ctx: Object = _ctx()
	if ctx == null:
		return last_error
	if sdk_int() < 29:
		return "ANDROID 10 OR NEWER IS NEEDED FOR THE IN-GAME INSTALL (API %d)" % sdk_int()
	var src: FileAccess = FileAccess.open(path, FileAccess.READ)
	if src == null:
		return "cannot read the downloaded file " + path
	var Uri: Object = JavaClassWrapper.wrap("android.net.Uri")
	var resolver: Object = ctx.getContentResolver()
	var values: Object = JavaClassWrapper.wrap("android.content.ContentValues").new()
	if resolver == null or values == null:
		return "no ContentResolver " + _exc()
	values.put("_display_name", path.get_file())
	values.put("mime_type", MIME_APK)
	values.put("relative_path", REL_DIR)
	var uri: Object = resolver.insert(Uri.parse(DOWNLOADS_URI), values)
	if uri == null:
		return "MediaStore refused the file " + _exc()
	print("[updater] android: staged as %s" % str(uri.toString()))
	var out: Object = resolver.openOutputStream(uri)
	if out == null:
		return "cannot open the output stream " + _exc()
	var total: int = src.get_length()
	var done: int = 0
	while not src.eof_reached():
		var buf: PackedByteArray = src.get_buffer(CHUNK_BYTES)
		if buf.is_empty():
			break
		out.write(buf)
		done += buf.size()
		var e: String = _exc()
		if e != "":
			return "copy failed after %d bytes: %s" % [done, e]
	out.flush()
	out.close()
	print("[updater] android: copied %d of %d bytes" % [done, total])
	if done != total:
		return "copy incomplete (%d of %d bytes)" % [done, total]
	# Same lesson as the settings intent: no-arg constructor + setAction (the String constructor is ambiguous in
	# the JNI wrapper and can yield an action-less intent that startActivity rejects without a visible error),
	# started from the activity. VIEW first, then INSTALL_PACKAGE; both carry the content:// grant.
	var errs: PackedStringArray = []
	for action in ["android.intent.action.VIEW", "android.intent.action.INSTALL_PACKAGE"]:
		var who: Object = _launcher()
		var intent: Object = JavaClassWrapper.wrap("android.content.Intent").new()
		if who == null or intent == null:
			errs.append("cannot build the install intent " + _exc())
			continue
		intent.setAction(action)
		intent.setDataAndType(uri, MIME_APK)
		intent.addFlags(FLAG_GRANT_READ | FLAG_NEW_TASK)
		who.startActivity(intent)
		var ex: String = _exc()
		print("[updater] android: install intent %s -> %s" % [action, "fired" if ex == "" else ex])
		if ex == "":
			return ""
		errs.append(ex)
	return " | ".join(errs)


## Opens the system Downloads app so the player can tap the APK by hand.
func open_download_folder() -> String:
	var ctx: Object = _ctx()
	if ctx == null:
		return last_error
	var intent: Object = JavaClassWrapper.wrap("android.content.Intent").new("android.intent.action.VIEW_DOWNLOADS")
	if intent == null:
		return "cannot build the intent " + _exc()
	intent.addFlags(FLAG_NEW_TASK)
	ctx.startActivity(intent)
	return _exc()
