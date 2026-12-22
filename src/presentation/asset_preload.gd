## Boot autoload: parses the original BK/AF files on worker threads so menu -> melee -> VS ->
## fight and mechlab transitions hit the static caches (BkFile._cache, OriginalData._af_cache)
## instead of parsing on the main thread. Order = likely use order. Disabled by --no-preload.
extends Node

const BKS: PackedStringArray = ["MELEE.BK", "VS.BK", "MECHLAB.BK", "ARENA0.BK", "ARENA1.BK",
	"ARENA2.BK", "ARENA3.BK", "ARENA4.BK", "NEWSROOM.BK"]
const HAR_COUNT: int = 11

## Resources kept referenced for the whole session so scene changes do not free and reload
## them (ResourceLoader only caches while something holds a reference).
const KEEP: PackedStringArray = [
	"res://assets/audio/unlicensed/menu_theme.ogg",
	"res://assets/audio/unlicensed/original/menu.ogg",
	"res://scenes/modes/melee_select.tscn",
	"res://scenes/modes/vs_screen.tscn",
	"res://scenes/modes/versus_proto.tscn",
	"res://scenes/tournament/mechlab.tscn",
	"res://assets/audio/unlicensed/original/arena0.ogg",
	"res://assets/audio/unlicensed/original/arena1.ogg",
	"res://assets/audio/unlicensed/original/arena2.ogg",
	"res://assets/audio/unlicensed/original/arena3.ogg",
	"res://assets/audio/unlicensed/original/arena4.ogg",
]

var _task: int = -1
var _pending: PackedStringArray = []
var _kept: Array[Resource] = []


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if "--no-preload" in args or "--check-data" in args or get_tree().get_script() != null:
		# -s script runs (unit tests) quit before threaded loads finish
		set_process(false)
		return
	_task = WorkerThreadPool.add_group_task(_load_one, BKS.size() + HAR_COUNT, 2, true, "asset preload")
	for p: String in KEEP:
		if ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p) == OK:
			_pending.append(p)


func _process(_d: float) -> void:
	for p: String in _pending.duplicate():
		var st: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_kept.append(ResourceLoader.load_threaded_get(p))
			_pending.erase(p)
		elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pending.erase(p)
	if _pending.is_empty():
		set_process(false)


func _load_one(i: int) -> void:
	if i < BKS.size():
		BkFile.load_path(OriginalData.find(BKS[i]))
	else:
		OriginalData.load_af(i - BKS.size())


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
