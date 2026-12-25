## Welder sound synchronised to the animated repair crew (VS.BK plug report).
## OMF:2100 addition (upstream has no sound here). The welder (anim 7) spawns a spark object (anim 6)
## whose frames are the visible flare: sprites A-C glow ('br'), later letters (Z) are blank gaps. Every
## contiguous run of visible frames is ONE flare: a weld burst starts on the tick that run's first frame
## is shown, lasts exactly the run's ticks (cut with a short fade) and is panned by the spark's x.
## Own samples assets/audio/sfx/weld_0..3.wav (tools/audio/make_weld_sfx.py), SOUNDS.DAT 14 fallback.
## Nothing is scheduled by a timer: no spark on screen = silence. --log-sounds prints each trigger.
class_name WeldSync
extends Node

const SPARK_ANIM: int = 6
const SAMPLES: int = 4
const PATH: String = "res://assets/audio/sfx/weld_%d.wav"
const VOLUME_DB: float = 0.0 # samples are pre-boosted (+7 dB, limiter, peak -1 dBFS, mean ~-13.6 dB)
const FADE_S: float = 0.02
const BUS: StringName = &"WeldPan"
const SOUND_FALLBACK: int = 14

var crew: BkAmbient
var bk: BkFile
## [tick, spark_anim, run_start_tick, run_ticks, frame_idx, sprite, pan, sample] per triggered burst.
var triggers: Array = []
var _runs: Dictionary = {}
var _last: Dictionary = {} # Obj instance id -> last tick triggered
var _n: int = 0
var _player: AudioStreamPlayer
var _panner: AudioEffectPanner
var _log: bool = false


func setup(c: BkAmbient, log_sounds: bool = false) -> void:
	crew = c
	bk = c.bk
	_log = log_sounds
	c.on_step = _on_step
	_player = AudioStreamPlayer.new()
	_player.bus = _ensure_bus()
	add_child(_player)


## [[start_tick, ticks], ...] of the visible flares of an animation (frames whose sprite exists).
static func flare_runs(anim: AnimScript, sprite_count: int) -> Array:
	var out: Array = []
	var cur: int = -1
	for i: int in anim.frame_count():
		var f: AnimScript.Frame = anim.get_frame(i)
		var t: int = anim.tick_pos_at_frame(i)
		if f.sprite >= 0 and f.sprite < sprite_count:
			if cur < 0:
				out.append([t, f.tick_len])
				cur = out.size() - 1
			else:
				out[cur][1] += f.tick_len
		else:
			cur = -1
	return out


static func pan_for(x: float) -> float:
	return clampf((x - 160.0) / 160.0, -1.0, 1.0)


func _ensure_bus() -> StringName:
	var idx: int = AudioServer.get_bus_index(BUS)
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")
		AudioServer.add_bus_effect(idx, AudioEffectPanner.new())
	_panner = AudioServer.get_bus_effect(idx, 0) as AudioEffectPanner
	return BUS


func _runs_for(m: AfFile.AfMove, anim: AnimScript) -> Array:
	if not _runs.has(m):
		_runs[m] = flare_runs(anim, m.sprites.size())
	return _runs[m]


func _on_step() -> void:
	for o: BkAmbient.Obj in crew.objs:
		if o.anim_id != SPARK_ANIM or o.dead or bk == null or not bk.anims.has(o.anim_id):
			continue
		var m: AfFile.AfMove = bk.anims[o.anim_id]
		for r: Array in _runs_for(m, o.anim):
			if int(r[0]) == o.tick and _last.get(o.get_instance_id(), -1) != o.tick:
				_last[o.get_instance_id()] = o.tick
				_trigger(o, r)


func _trigger(o: BkAmbient.Obj, run: Array) -> void:
	if o.pos.x < 0.0 or o.pos.x > 320.0 or o.pos.y < 0.0 or o.pos.y > 200.0:
		return # engineer out of frame
	var pan: float = pan_for(o.pos.x)
	var idx: int = _n % SAMPLES
	_n += 1
	triggers.append([crew.gs_tick, o.anim_id, int(run[0]), int(run[1]), o.frame_idx, o.sprite, pan, idx])
	if _log:
		print("[weld] tick=%d spark_tick=%d frame=%d sprite=%d run_ticks=%d dur=%.2fs pan=%.2f x=%d sample=%d" % [
			crew.gs_tick, o.tick, o.frame_idx, o.sprite, int(run[1]), int(run[1]) * BkAmbient.MS_PER_TICK / 1000.0, pan, int(o.pos.x), idx])
	var dur: float = int(run[1]) * BkAmbient.MS_PER_TICK / 1000.0
	var path: String = PATH % idx
	if _player == null or not is_inside_tree():
		return
	if not ResourceLoader.exists(path):
		get_node("/root/Sfx").call("play", SOUND_FALLBACK, {"volume": 60, "pan": int(pan * 100)})
		return
	if _panner != null:
		_panner.pan = pan
	_player.stream = load(path)
	_player.volume_db = VOLUME_DB
	_player.play()
	var tw: Tween = create_tween()
	tw.tween_interval(maxf(0.0, dur - FADE_S))
	tw.tween_property(_player, "volume_db", -60.0, FADE_S)
	tw.tween_callback(_player.stop)
