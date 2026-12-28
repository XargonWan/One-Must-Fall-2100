## Pure parts of the auto-updater (no nodes, no network): build identity, GitHub release parsing,
## asset choice per platform, revision comparison, apply rules, hash check, atomic file swap and the
## failed-attempt counter. Driven by src/updater/updater.gd; docs/design/UPDATER.md.
class_name UpdateLogic
extends RefCounted

const OWNER_REPO: String = "XargonWan/One-Must-Fall-2100"
const API_URL: String = "https://api.github.com/repos/" + OWNER_REPO + "/releases/tags/"
const DOWNLOAD_PREFIX: String = "https://github.com/" + OWNER_REPO + "/releases/download/"
const BUILD_INFO: String = "res://data/build_info.json"
const SUMS_NAME: String = "SHA256SUMS"
const MODES: Array[String] = ["AUTO", "ASK", "OFF"]

## Asset-name suffix per OS.get_name() (release.yml: OMF2100-<ver>-<rev>-<suffix>).
const SUFFIX: Dictionary = {
	"Linux": "-linux-x86_64.AppImage", "Windows": "-windows-x86_64.exe", "Android": "-android.apk",
}


## Running build identity: {rev, version, kind, platform, built_at}; no stamp file = dev build.
static func build_info(path: String = BUILD_INFO) -> Dictionary:
	var info: Dictionary = {"rev": "", "version": "", "kind": "dev", "platform": "", "built_at": 0}
	if FileAccess.file_exists(path):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if j is Dictionary:
			info.merge(j, true)
	return info


## Which release tag the build follows (CHANNEL ROLLING now; official later = "latest").
static func channel_tag(kind: String) -> String:
	return "rolling" if kind == "rolling" else ("latest" if kind == "official" else "")


## GitHub API URL of the channel: rolling = releases/tags/rolling (prerelease replaced in place),
## official = releases/latest (newest NON-prerelease). "" for local/dev builds.
static func api_url(kind: String) -> String:
	var t: String = channel_tag(kind)
	if t == "":
		return ""
	return API_URL.replace("/releases/tags/", "/releases/latest") if t == "latest" else API_URL + t


## Player-facing reason of a failed HTTP check (result = HTTPRequest.Result, code = HTTP status).
static func fail_reason(result: int, code: int) -> String:
	if result != 0:
		const R: Dictionary = {1: "CHUNK MISMATCH", 2: "CANNOT CONNECT (NO NETWORK?)", 3: "CANNOT RESOLVE HOST", 4: "CONNECTION ERROR",
			5: "TLS HANDSHAKE ERROR", 6: "NO RESPONSE", 7: "BODY TOO BIG", 8: "REQUEST FAILED", 9: "CANNOT OPEN FILE",
			10: "CANNOT WRITE FILE", 11: "TOO MANY REDIRECTS", 12: "TIMED OUT"}
		return "COULD NOT REACH GITHUB: " + String(R.get(result, "ERROR %d" % result))
	if code == 403 or code == 429:
		return "COULD NOT REACH GITHUB: RATE LIMITED (HTTP %d)" % code
	if code == 404:
		return "NO RELEASE FOUND (HTTP 404)"
	return "COULD NOT REACH GITHUB: HTTP %d" % code


## The updater (config rows, check, overlay) exists only in CI-built rolling/official builds.
## kind local/dev (local AppImage, editor, no stamp file) hides and disables everything.
static func available(info: Dictionary) -> bool:
	return String(info.get("kind", "")) in ["rolling", "official"] and String(info.get("rev", "")) != ""


## Test override `--update-url=<prefix> --allow-insecure-update-url`: ONLY for dev/local builds.
static func test_override(info: Dictionary, args: PackedStringArray) -> String:
	if String(info.get("kind", "dev")) in ["rolling", "official"] or not "--allow-insecure-update-url" in args:
		return ""
	for a: String in args:
		if a.begins_with("--update-url="):
			return a.get_slice("=", 1)
	return ""


## Updating is only for stamped rolling/official builds, never dev/editor/headless/opt-out.
static func enabled(info: Dictionary, args: PackedStringArray, env_no_update: String, headless: bool) -> bool:
	if headless or env_no_update == "1" or "--no-update" in args:
		return false
	return String(info.get("kind", "dev")) in ["rolling", "official"] and available(info)


## Revision embedded in an asset name `OMF2100-<ver>-<rev>-<suffix>`; "" when it does not match.
static func rev_from_asset(name: String, suffix: String) -> String:
	if not name.begins_with("OMF2100-") or not name.ends_with(suffix):
		return ""
	var mid: String = name.trim_prefix("OMF2100-").trim_suffix(suffix) # "<ver>-<rev>"
	var i: int = mid.rfind("-")
	return mid.substr(i + 1) if i >= 0 else ""


## Version part of an asset name `OMF2100-<semver>-<rev>-<suffix>` ("" when it does not match).
static func version_from_asset(name: String, suffix: String) -> String:
	if rev_from_asset(name, suffix) == "":
		return ""
	var mid: String = name.trim_prefix("OMF2100-").trim_suffix(suffix)
	return mid.substr(0, mid.rfind("-"))


## SemVer 2.0 precedence: -1/0/1. Build metadata ignored; a pre-release is lower than its release;
## numeric identifiers compare as numbers, others lexically, fewer fields lower. Unparsable = lowest.
static func semver_cmp(a: String, b: String) -> int:
	var pa: Dictionary = _semver(a)
	var pb: Dictionary = _semver(b)
	if pa.is_empty() or pb.is_empty():
		return 0 if pa.is_empty() and pb.is_empty() else (-1 if pa.is_empty() else 1)
	for i: int in 3:
		if pa.core[i] != pb.core[i]:
			return -1 if pa.core[i] < pb.core[i] else 1
	var ra: PackedStringArray = pa.pre
	var rb: PackedStringArray = pb.pre
	if ra.is_empty() or rb.is_empty():
		return 0 if ra.is_empty() == rb.is_empty() else (1 if ra.is_empty() else -1)
	for i: int in mini(ra.size(), rb.size()):
		if ra[i] == rb[i]:
			continue
		var na: bool = ra[i].is_valid_int()
		var nb: bool = rb[i].is_valid_int()
		if na and nb:
			return -1 if ra[i].to_int() < rb[i].to_int() else 1
		if na != nb:
			return -1 if na else 1
		return -1 if ra[i] < rb[i] else 1
	return 0 if ra.size() == rb.size() else (-1 if ra.size() < rb.size() else 1)


static func _semver(v: String) -> Dictionary:
	v = v.trim_prefix("v").get_slice("+", 0)
	var pre: PackedStringArray = []
	if "-" in v:
		pre = v.substr(v.find("-") + 1).split(".")
		v = v.get_slice("-", 0)
	var c: PackedStringArray = v.split(".")
	if c.size() != 3 or not (c[0].is_valid_int() and c[1].is_valid_int() and c[2].is_valid_int()):
		return {}
	return {"core": [c[0].to_int(), c[1].to_int(), c[2].to_int()], "pre": pre}


## Parses the GitHub release JSON for this platform. Returns {} when unusable, else
## {rev, name, url, size, sums_url, published}. Only github.com release asset URLs of this repo count.
static func parse_release(json_text: String, os_name: String, allow_url: String = "") -> Dictionary:
	var j: Variant = JSON.parse_string(json_text)
	if not (j is Dictionary) or not SUFFIX.has(os_name):
		return {}
	var suffix: String = SUFFIX[os_name]
	var out: Dictionary = {}
	var sums_url: String = ""
	for a: Variant in j.get("assets", []):
		if not (a is Dictionary):
			continue
		var url: String = String(a.get("browser_download_url", ""))
		if not url_allowed(url, allow_url):
			continue
		var name: String = String(a.get("name", ""))
		if name == SUMS_NAME:
			sums_url = url
		elif rev_from_asset(name, suffix) != "":
			out = {"rev": rev_from_asset(name, suffix), "version": version_from_asset(name, suffix), "name": name, "url": url,
				"size": int(a.get("size", 0)), "published": String(j.get("published_at", ""))}
	if out.is_empty():
		return {}
	out["sums_url"] = sums_url
	return out


## Only https://github.com/<this repo>/releases/download/... (or the dev-only override prefix).
static func url_allowed(url: String, allow_url: String = "") -> bool:
	if url.begins_with(DOWNLOAD_PREFIX):
		return true
	return allow_url != "" and url.begins_with(allow_url)


## Newer = higher SemVer precedence; equal SemVer but another rev (rebuild) counts only when published after
## this build was made, so a dev/newer-than-rolling build is never "updated" to an older rolling.
static func is_newer(running_rev: String, built_at: int, release: Dictionary, running_version: String = "") -> bool:
	if release.is_empty() or running_rev == "" or String(release.rev) == running_rev:
		return false
	var c: int = semver_cmp(String(release.get("version", "")), running_version)
	if c != 0 and running_version != "" and release.get("version", "") != "":
		return c > 0
	var pub: int = Time.get_unix_time_from_datetime_string(String(release.get("published", "")))
	return pub <= 0 or pub > built_at


## Looks up `name` in a sha256sum-style text ("<hex>  <name>" lines). "" when absent.
static func hash_from_sums(sums: String, name: String) -> String:
	for line: String in sums.split("\n"):
		var p: PackedStringArray = line.strip_edges().split(" ", false)
		if p.size() >= 2 and p[p.size() - 1].trim_prefix("*") == name and p[0].length() == 64:
			return p[0].to_lower()
	return ""


## Never install an unverified or partial file: exact size, and the hash when one is published.
static func verify_file(path: String, size: int, sha256: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null or (size > 0 and f.get_length() != size) or f.get_length() == 0:
		return false
	f = null
	return sha256 == "" or FileAccess.get_sha256(path) == sha256.to_lower()


## When the downloaded update may be applied. busy = match, tournament round, save, intro...
## AUTO/ASK both wait for an idle main menu; OFF never. `attempted` = this rev was already tried.
static func should_apply(mode: String, ready: bool, idle_in_menu: bool, busy: bool, attempted: bool) -> bool:
	return mode != "OFF" and ready and idle_in_menu and not busy and not attempted


## Seconds of cancellable countdown before AUTO installs; ASK waits for the user (-1).
static func countdown_for(mode: String) -> int:
	return 5 if mode == "AUTO" else -1


## Atomic swap of `new_file` over `target`, keeping one `.bak`. Copies next to the target first
## (same file system, so the final rename is atomic). Returns "" on success or an error text.
static func replace_file(new_file: String, target: String) -> String:
	var staged: String = target + ".new"
	var bak: String = target + ".bak"
	if DirAccess.copy_absolute(new_file, staged) != OK:
		return "cannot write next to " + target
	FileAccess.set_unix_permissions(staged, 493)
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	if FileAccess.file_exists(target) and DirAccess.rename_absolute(target, bak) != OK:
		DirAccess.remove_absolute(staged)
		return "cannot keep backup"
	if DirAccess.rename_absolute(staged, target) != OK:
		DirAccess.rename_absolute(bak, target) # restore the old build
		DirAccess.remove_absolute(staged)
		return "cannot move the new build into place"
	return ""


## Failed-attempt memory: user://updates/last_attempt.json {rev, from}. Skip auto-install of a rev that
## was already attempted while the running rev is unchanged (a crashing new build never loops).
static func attempted(dir: String, release_rev: String, running_rev: String) -> bool:
	var p: String = dir.path_join("last_attempt.json")
	if not FileAccess.file_exists(p):
		return false
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return j is Dictionary and String(j.get("rev", "")) == release_rev and String(j.get("from", "")) == running_rev


static func record_attempt(dir: String, release_rev: String, running_rev: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var f: FileAccess = FileAccess.open(dir.path_join("last_attempt.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"rev": release_rev, "from": running_rev}))


## Deletes every file in the updates dir except `keep` (old downloads, partial files).
static func clean_dir(dir: String, keep: PackedStringArray = []) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f != "last_attempt.json" and not f in keep:
			DirAccess.remove_absolute(dir.path_join(f))


## Windows helper script: waits for the game PID, swaps the exe keeping .bak, relaunches.
static func windows_script(pid: int, new_exe: String, exe: String) -> String:
	var n: String = new_exe.replace("/", "\\")
	var e: String = exe.replace("/", "\\")
	return "@echo off\r\n:wait\r\ntasklist /FI \"PID eq %d\" 2>nul | find \"%d\" >nul\r\nif not errorlevel 1 (\r\n  timeout /t 1 /nobreak >nul\r\n  goto wait\r\n)\r\n" % [pid, pid] \
		+ "if exist \"%s.bak\" del /q \"%s.bak\"\r\nmove /y \"%s\" \"%s.bak\" >nul\r\nmove /y \"%s\" \"%s\" >nul\r\n" % [e, e, e, e, n, e] \
		+ "start \"\" \"%s\"\r\ndel \"%%~f0\"\r\n" % e
