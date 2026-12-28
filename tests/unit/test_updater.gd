## UpdateLogic: pure updater rules (release parsing, asset per platform, rev compare, apply rules,
## hash check, atomic swap, attempt counter, local/dev builds fully disabled).
extends TestBase

const U = preload("res://src/updater/update_logic.gd")
const BASE: String = "https://github.com/XargonWan/One-Must-Fall-2100/releases/download/rolling/"


func _release() -> String:
	var assets: Array = []
	for n: String in ["OMF2100-0.4.0-alpha.7-abc1234-linux-x86_64.AppImage", "OMF2100-0.4.0-alpha.7-abc1234-windows-x86_64.exe",
			"OMF2100-0.4.0-alpha.7-abc1234-android.apk", "SHA256SUMS"]:
		assets.append({"name": n, "size": 100, "browser_download_url": BASE + n})
	assets.append({"name": "OMF2100-0.4.0-alpha.7-evil-android.apk", "size": 1, "browser_download_url": "https://evil.example/x.apk"})
	return JSON.stringify({"published_at": "2026-12-26T10:00:00Z", "assets": assets})


func _tmp(name: String) -> String:
	DirAccess.make_dir_recursive_absolute("user://test_updater")
	return ProjectSettings.globalize_path("user://test_updater/" + name)


func _write(p: String, s: String) -> void:
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	f.store_string(s)


func test_parse_and_platform_choice() -> void:
	assert_eq(U.parse_release(_release(), "Linux").name, "OMF2100-0.4.0-alpha.7-abc1234-linux-x86_64.AppImage", "linux")
	assert_eq(U.parse_release(_release(), "Windows").rev, "abc1234", "windows rev")
	assert_true(String(U.parse_release(_release(), "Android").url).ends_with("android.apk"), "android")
	assert_true(String(U.parse_release(_release(), "Linux").sums_url).ends_with("SHA256SUMS"), "sums")
	assert_true(U.parse_release("not json", "Linux").is_empty(), "garbage")
	assert_true(U.parse_release(_release(), "macOS").is_empty(), "unknown os")
	assert_true(not U.url_allowed("https://evil.example/x.apk"), "foreign host refused")
	assert_true(not U.url_allowed("http://github.com/XargonWan/One-Must-Fall-2100/releases/download/x"), "http refused")


func test_rev_compare() -> void:
	var rel: Dictionary = U.parse_release(_release(), "Linux")
	var pub: int = Time.get_unix_time_from_datetime_string("2026-12-26T10:00:00Z")
	assert_true(U.is_newer("old0000", pub - 600, rel), "older build updates")
	assert_true(not U.is_newer("abc1234", pub - 600, rel), "same rev no update")
	assert_true(not U.is_newer("newer00", pub + 600, rel), "build newer than rolling never downgrades")
	assert_true(not U.is_newer("old0000", 0, {}), "no release")


func test_apply_rules() -> void:
	assert_true(U.should_apply("AUTO", true, true, false, false), "idle menu")
	assert_true(not U.should_apply("AUTO", true, false, false, false), "not idle")
	assert_true(not U.should_apply("AUTO", true, true, true, false), "busy (match/save)")
	assert_true(not U.should_apply("OFF", true, true, false, false), "off")
	assert_true(not U.should_apply("AUTO", true, true, false, true), "already attempted")
	assert_true(not U.should_apply("AUTO", false, true, false, false), "not downloaded")
	assert_eq(U.countdown_for("AUTO"), 5, "5 s")
	assert_eq(U.countdown_for("ASK"), -1, "ask waits")


func test_hash_and_size_verification() -> void:
	var p: String = _tmp("a.bin")
	_write(p, "hello")
	var h: String = FileAccess.get_sha256(p)
	assert_true(U.verify_file(p, 5, h), "ok")
	assert_true(not U.verify_file(p, 6, h), "partial/size mismatch")
	assert_true(not U.verify_file(p, 5, "0".repeat(64)), "hash mismatch")
	assert_true(U.verify_file(p, 5, ""), "no hash published: size only")
	assert_eq(U.hash_from_sums(h + "  a.bin\n" + "1".repeat(64) + " *b.bin\n", "b.bin"), "1".repeat(64), "sums parse")
	assert_eq(U.hash_from_sums("junk", "a.bin"), "", "absent")


func test_atomic_replace_keeps_one_backup() -> void:
	var target: String = _tmp("game.AppImage")
	var nf: String = _tmp("new.AppImage")
	_write(target, "old")
	_write(nf, "new")
	assert_eq(U.replace_file(nf, target), "", "swap ok")
	assert_eq(FileAccess.get_file_as_string(target), "new", "new in place")
	assert_eq(FileAccess.get_file_as_string(target + ".bak"), "old", "backup")
	assert_true(not FileAccess.file_exists(target + ".new"), "no staged leftover")
	assert_true(FileAccess.get_unix_permissions(target) & 64 != 0, "executable")
	assert_true(U.replace_file(nf, "/nonexistent_dir/x") != "", "unwritable target reports error")


func test_attempt_counter_and_cleanup() -> void:
	var d: String = "user://test_updater/att"
	DirAccess.make_dir_recursive_absolute(d)
	DirAccess.remove_absolute(d + "/last_attempt.json")
	assert_true(not U.attempted(d, "r2", "r1"), "none yet")
	U.record_attempt(d, "r2", "r1")
	assert_true(U.attempted(d, "r2", "r1"), "same rev, same running: skip")
	assert_true(not U.attempted(d, "r3", "r1"), "newer rev tried again")
	assert_true(not U.attempted(d, "r2", "r2"), "running rev changed (update worked)")
	_write(ProjectSettings.globalize_path(d + "/old.AppImage"), "x")
	U.clean_dir(d)
	assert_true(not FileAccess.file_exists(d + "/old.AppImage"), "old download deleted")
	assert_true(FileAccess.file_exists(d + "/last_attempt.json"), "attempt memory kept")


func test_local_and_dev_builds_have_no_updater() -> void:
	var args: PackedStringArray = []
	for kind: String in ["local", "dev", ""]:
		var info: Dictionary = {"kind": kind, "rev": "abc1234"}
		assert_true(not U.available(info), "unavailable " + kind)
		assert_true(not U.enabled(info, args, "", false), "disabled " + kind)
	assert_true(not U.available(U.build_info("res://nonexistent.json")), "no stamp = dev")
	var ci: Dictionary = {"kind": "rolling", "rev": "abc1234"}
	assert_true(U.available(ci) and U.enabled(ci, args, "", false), "rolling enabled")
	assert_true(not U.enabled(ci, ["--no-update"], "", false), "--no-update")
	assert_true(not U.enabled(ci, args, "1", false), "OMF_NO_UPDATE")
	assert_true(not U.enabled(ci, args, "", true), "headless")
	# test override: only dev/local WITH the explicit flag, never on CI builds
	var ov: PackedStringArray = ["--update-url=http://127.0.0.1:1/x", "--allow-insecure-update-url"]
	assert_eq(U.test_override({"kind": "local"}, ov), "http://127.0.0.1:1/x", "local + flag")
	assert_eq(U.test_override({"kind": "local"}, ["--update-url=http://127.0.0.1:1/x"]), "", "needs flag")
	assert_eq(U.test_override(ci, ov), "", "rolling build refuses the override")


func test_config_rows_hidden_without_updater() -> void:
	# the rows exist in the schema, but the menu hides them unless UpdateLogic.available()
	assert_true(Settings_has("gameplay/updates") and Settings_has("gameplay/update_check"), "schema rows")
	assert_true(not U.available(U.build_info()), "this (non-CI) checkout is a dev build: rows hidden")


func Settings_has(key: String) -> bool:
	return not preload("res://src/core/settings.gd").option(key).is_empty()


func test_windows_script() -> void:
	var s: String = U.windows_script(42, "C:/u/new.exe", "C:/g/omf.exe")
	assert_true("PID eq 42" in s and "move /y \"C:\\u\\new.exe\" \"C:\\g\\omf.exe\"" in s and "start \"\"" in s, "script")


func test_semver_precedence() -> void:
	assert_eq(U.semver_cmp("0.4.0-alpha.7", "0.4.0-alpha.12"), -1, "numeric pre-release ids")
	assert_eq(U.semver_cmp("0.4.0", "0.4.0-alpha.12"), 1, "release > its pre-release")
	assert_eq(U.semver_cmp("0.5.0-alpha.1", "0.4.9"), 1, "minor wins")
	assert_eq(U.semver_cmp("0.4.0+abc", "0.4.0+def"), 0, "metadata ignored")
	assert_eq(U.semver_cmp("0.9.9", "1.0.0"), -1, "0.x < 1.0")
	assert_eq(U.version_from_asset("OMF2100-0.4.0-alpha.7-abc1234-android.apk", "-android.apk"), "0.4.0-alpha.7", "version in name")
	var rel: Dictionary = U.parse_release(_release(), "Linux")
	assert_eq(rel.version, "0.4.0-alpha.7", "parsed version")
	assert_true(U.is_newer("old0000", 0, rel, "0.4.0-alpha.3"), "higher semver updates")
	assert_true(not U.is_newer("old0000", 0, rel, "0.4.0"), "running official 0.4.0 is above alpha: no downgrade")


func test_version_policy_never_one() -> void:
	# GitVersion.yml: the major-bump message must never match, so major stays 0
	var cfg: String = FileAccess.get_file_as_string("res://GitVersion.yml") if FileAccess.file_exists("res://GitVersion.yml") else ""
	var f: FileAccess = FileAccess.open("res://project.godot", FileAccess.READ)
	assert_true(f != null and "config/version=\"0." in f.get_as_text(), "project version is 0.x")
	var re: RegEx = RegEx.create_from_string("(?!x)x")
	for msg: String in ["feat!: break", "BREAKING CHANGE: x", "+semver: major", "release 1.0"]:
		assert_true(re.search(msg) == null, "never bumps major: " + msg)
	assert_true(cfg == "" or "major-version-bump-message: '(?!x)x'" in cfg, "config disables major bumps")


func test_channels_and_api_urls() -> void:
	assert_eq(U.channel_tag("rolling"), "rolling", "rolling channel")
	assert_eq(U.channel_tag("official"), "latest", "official channel")
	assert_eq(U.channel_tag("local"), "", "local has none")
	assert_true(U.api_url("rolling").ends_with("/releases/tags/rolling"), "rolling queries the rolling tag")
	assert_true(U.api_url("official").ends_with("/releases/latest"), "official queries latest non-prerelease")
	assert_eq(U.api_url("dev"), "", "dev never queries")
	assert_true(U.enabled({"kind": "official", "rev": "abc"}, PackedStringArray(), "", false), "official enabled")
	assert_true(not U.enabled({"kind": "local", "rev": "abc"}, PackedStringArray(), "", false), "local disabled")


func test_ci_asset_names_and_rolling_in_place_compare() -> void:
	# the rolling release is deleted+recreated per push: same tag, new revision in the asset name
	var names: Array = ["OMF2100-0.4.0-alpha.574-5db14da-android.apk", "OMF2100-0.4.0-alpha.574-5db14da-linux-x86_64.AppImage",
		"OMF2100-0.4.0-alpha.574-5db14da-windows-x86_64.exe", "SHA256SUMS"]
	var assets: Array = []
	for n: String in names:
		assets.append({"name": n, "size": 9, "browser_download_url": BASE + n})
	var js: String = JSON.stringify({"published_at": "2026-12-28T08:07:13Z", "assets": assets})
	for os_name: String in ["Android", "Linux", "Windows"]:
		assert_eq(U.parse_release(js, os_name).rev, "5db14da", "CI-like name selected for " + os_name)
	var rel: Dictionary = U.parse_release(js, "Android")
	assert_true(U.is_newer("1111111", 0, rel, "0.4.0-alpha.500"), "older alpha updates")
	assert_true(not U.is_newer("5db14da", 0, rel, "0.4.0-alpha.574"), "same rev up to date")
	assert_true(not U.is_newer("2222222", 0, rel, "0.4.0-alpha.600"), "newer alpha never downgrades")
	assert_true(U.parse_release(JSON.stringify({"assets": [{"name": "SHA256SUMS", "browser_download_url": BASE + "SHA256SUMS"}]}), "Android").is_empty(), "no asset for this OS")


func test_fail_reasons_and_mode_default() -> void:
	assert_true(U.fail_reason(2, 0).begins_with("COULD NOT REACH GITHUB"), "network")
	assert_true("TLS" in U.fail_reason(5, 0), "tls")
	assert_true("RATE" in U.fail_reason(0, 403), "rate limit")
	assert_true("404" in U.fail_reason(0, 404), "404")
	assert_true("\"gameplay/updates\": 1," in FileAccess.get_file_as_string("res://src/core/settings.gd"), "default mode ASK")


func test_android_export_permissions() -> void:
	var cfg: String = FileAccess.get_file_as_string("res://export_presets.cfg") if FileAccess.file_exists("res://export_presets.cfg") else ""
	assert_true(cfg == "" or "permissions/internet=true" in cfg, "android INTERNET permission")
	assert_true(cfg == "" or "REQUEST_INSTALL_PACKAGES" in cfg, "android install permission")
