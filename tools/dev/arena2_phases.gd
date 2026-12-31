## Force local ARENA2.BK sprite tracks in isolation, not the disabled hazard scheduler.
## godot --path . -s tools/dev/arena2_phases.gd -- --out=/absolute/scratch/directory
## Static screenshots only. Sprite tint only; no scene-wide flashes, sounds or damage.
extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var bk: BkFile = BkFile.load_path(OriginalData.find("ARENA2.BK"))
	if not out.is_absolute_path() or not DirAccess.dir_exists_absolute(out) or bk == null or bk.palettes.is_empty():
		push_error("Requires local ARENA2.BK and --out= pointing to an existing absolute scratch directory")
		quit(1)
		return
	var view: ArenaView3D = ArenaView3D.new()
	if not view.setup(root, 2):
		quit(1)
		return
	var cache: SpriteCache = SpriteCache.new()
	var sprite: Sprite2D = Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.viewport.add_child(sprite)
	for i: int in 4:
		await RenderingServer.frame_post_draw
	for id: int in [0, 1, 2, 3, 4, 5, 12]:
		var player: BkAmbient = BkAmbient.new(bk)
		var move: AfFile.AfMove = bk.anims[id]
		var obj: BkAmbient.Obj = player.add(id, Vector2(move.start_x, move.start_y))
		var last: int = -1
		for tick: int in range(obj.anim.total_ticks() + 1):
			if obj.dead or obj.frame_idx != last:
				last = obj.frame_idx
				var draws: Array = player.draw_list()
				sprite.visible = not draws.is_empty()
				if sprite.visible:
					var d: Array = draws[0]
					cache.setup(player.frame_palette(obj), PackedColorArray(), [])
					sprite.texture = cache.texture(-1, "bk", id, d[1], move.sprites[d[1]], int(d[3]))
					sprite.scale = Vector2(view.viewport.size) / Vector2(320, 200)
					sprite.position = d[2] * sprite.scale
				await RenderingServer.frame_post_draw
				var path: String = out.path_join("id%02d_t%02d.png" % [id, tick])
				if view.viewport.get_texture().get_image().save_png(path) != OK:
					quit(1)
					return
				print(id, " tick=", tick, " draws=", draws)
			player.step()
	view.free_view()
	quit()
