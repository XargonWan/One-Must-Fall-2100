## 3D arena backdrop (docs/design/ARENAS_3D.md). On by default, `--arena3d=off` / Settings ARENA 3D = OFF (2D BK path
## is untouched). Renders `res://scenes/arenas/arena_<id>_3d.tscn` in its own SubViewport with a camera
## matched to the 2D framing: the play plane (z = 0) projects 1:1 onto the logical 320x200 view
## (1 logical px = PX m), so the playfield rect and the floor line (y 190) land on the same screen
## pixels as the BK. Everything behind the plane is genuine depth (parallax); geometry may extend
## laterally beyond the 320 px field and shows when the dynamic camera zooms out / pans past the edge.
class_name ArenaView3D
extends RefCounted

const PX: float = 0.05 # metres per logical pixel (same as HarView3D)
const DIST: float = 40.0 # camera distance from the play plane
const NEAR: float = 1.0
const FAR: float = 700.0
const SCENE: String = "res://scenes/arenas/arena_%d_3d.tscn"
const SCALE: int = 4 # viewport px per logical px (HarView3D uses the same)

var viewport: SubViewport
var camera: Camera3D
var root: Node3D
var arena_id: int = -1
## Eye height in logical rows above the screen bottom: set by the arena scene (its horizon row).
var eye_y: float = 100.0 * PX


## `--arena3d=on|off` (also `--arena3d` = on). Default ON (arenas without a 3D scene keep the 2D BK).
## Without the flag the Settings row "ARENA 3D" (graphics/arena3d, default ON) decides; `use_setting`
## false = flag only (tests; the flag-less value is then the default ON).
static func flag_enabled(args: PackedStringArray = OS.get_cmdline_user_args(), use_setting: bool = true) -> bool:
	var on: bool = true
	var seen: bool = false
	for a: String in args:
		if a == "--arena3d" or a == "--arena3d=on":
			on = true
			seen = true
		elif a == "--arena3d=off":
			on = false
			seen = true
	if not seen and use_setting:
		var loop: SceneTree = Engine.get_main_loop() as SceneTree
		if loop != null and loop.root.has_node("Settings"):
			on = bool(loop.root.get_node("Settings").get_value("graphics/arena3d"))
	return on


static func has_scene(id: int) -> bool:
	return ResourceLoader.exists(SCENE % id)


## Frustum parameters of the matched camera for a logical visible rect `vis` (320x200 = default frame).
## Returns {pos: Vector3, size: float (height at near), offset: Vector2 (at near)}.
static func frame(vis: Rect2, eye: float) -> Dictionary:
	var c: Vector2 = vis.get_center()
	var cx: float = (c.x - 160.0) * PX
	var cy: float = (200.0 - c.y) * PX
	var h_world: float = vis.size.y * PX # world height visible on the play plane
	return {
		"pos": Vector3(cx, eye, DIST),
		"size": h_world * NEAR / DIST,
		"offset": Vector2(0.0, (cy - eye) * NEAR / DIST),
	}


## Screen position (0..1 of the viewport) of a point on the play plane (z = 0) for `vis`; pure math twin
## of the camera above, used by the tests and the overlay tool.
static func plane_to_screen(p: Vector2, vis: Rect2) -> Vector2:
	return (p - vis.position) / vis.size


const GUIDE_COLOR: Color = Color(1, 0, 1)
## Playfield guide rects (logical px) shared by the 2D reference guides and the 3D markers:
## wall lines x=20 / x=300 (rows 10..190), floor line row 190 (x 20..300), 4 px squares near the corners of the 320x200 frame (top ones below the HUD bars).
const GUIDE_RECTS: Array[Rect2] = [
	Rect2(20, 10, 1, 181), Rect2(300, 10, 1, 181), Rect2(20, 190, 281, 1),
	Rect2(2, 26, 4, 4), Rect2(314, 26, 4, 4), Rect2(2, 194, 4, 4), Rect2(314, 194, 4, 4),
]


static func draw_guides(ci: CanvasItem) -> void:
	for r: Rect2 in GUIDE_RECTS:
		ci.draw_rect(r, GUIDE_COLOR)


## Letterbox scale of the 320x200 logical frame in a window of `win` px: min(w/320, h/200). The
## playfield keeps this scale (height-defined whenever the window is wider than 1.6:1).
static func fit_scale(win: Vector2) -> float:
	return minf(win.x / 320.0, win.y / 200.0)


## The whole WINDOW in logical px (320x200 centred by `fit_scale`; wider windows add lateral logical
## space, 4:3 adds vertical), mapped back through the dynamic camera's world transform `xf`
## (logical -> logical) into the camera's pre-transform space. The 3D layers are drawn over this rect.
## Hit shake is applied after zoom, in logical screen pixels. Include it in the inverse so
## the cameras reveal new scenery instead of shifting the texture off the window edge.
static func window_rect(win: Vector2, xf: Transform2D = Transform2D.IDENTITY, shake: Vector2 = Vector2.ZERO) -> Rect2:
	var s: float = fit_scale(win)
	var w: Rect2 = Rect2(-(win - Vector2(320, 200) * s) * 0.5 / s, win / s)
	return xf.translated(shake).affine_inverse() * w


## Pixel budget: phones keep (at most) 1.2x the old 1280x800 pixel count once the window has more
## than 1.5x that count; `render_scale` (Settings video/render_scale, 0.25..1) applies on top.
const BASE_PIXELS: float = 1280.0 * 800.0
const BUDGET_TRIGGER: float = 1.5
const BUDGET_MAX: float = 1.2


## SubViewport size for a window: the window itself, shrunk (aspect kept) under the phone budget.
static func viewport_size(win: Vector2, render_scale: float = 1.0, budget: bool = false) -> Vector2i:
	var f: float = 1.0
	var px: float = win.x * win.y
	if budget and px > BASE_PIXELS * BUDGET_TRIGGER:
		var eff: float = px * render_scale * render_scale
		if eff > BASE_PIXELS * BUDGET_MAX:
			f = sqrt(BASE_PIXELS * BUDGET_MAX / eff)
	return Vector2i(maxi(2, roundi(win.x * f)), maxi(2, roundi(win.y * f)))


## True on phones (or `--arena3d-budget` for desktop tests).
static func budget_active(args: PackedStringArray = OS.get_cmdline_user_args()) -> bool:
	return OS.has_feature("mobile") or args.has("--arena3d-budget")


## Resizes the viewport (window changes; no-op when equal).
func resize(win: Vector2) -> void:
	if viewport == null:
		return
	var rs: float = 1.0
	var st: Node = SettingsRef.node()
	if st != null:
		rs = clampf(int(st.get_value("video/render_scale")) / 100.0, 0.25, 1.0)
	var px: Vector2i = viewport_size(win, rs, budget_active())
	if viewport.size != px:
		viewport.size = px


func setup(parent: Node, id: int, win: Vector2 = Vector2(320 * SCALE, 200 * SCALE)) -> bool:
	if not has_scene(id):
		return false
	arena_id = id
	viewport = SubViewport.new()
	viewport.size = Vector2i(320 * SCALE, 200 * SCALE)
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	var st: Node = SettingsRef.node()
	if st != null:
		st.configure_viewport(viewport)
	else:
		viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(viewport)
	root = (load(SCENE % id) as PackedScene).instantiate() as Node3D
	viewport.add_child(root)
	var consts: Dictionary = (root.get_script() as Script).get_script_constant_map()
	eye_y = (200.0 - float(consts.get("EYE_ROW", 100.0))) * PX
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_FRUSTUM
	camera.near = NEAR
	camera.far = FAR
	viewport.add_child(camera)
	resize(win)
	set_view(Rect2(0, 0, 320, 200))
	return true


## Frames the logical rect `vis` (the dynamic camera's visible rect, may extend past 0..320).
func set_view(vis: Rect2) -> void:
	if camera == null:
		return
	var f: Dictionary = frame(vis, eye_y)
	camera.position = f["pos"]
	camera.size = f["size"]
	camera.frustum_offset = f["offset"]
	if root != null and root.has_method("on_view"):
		root.call("on_view", vis)


func free_view() -> void:
	if viewport != null and viewport.get_parent() != null:
		viewport.get_parent().remove_child(viewport)
		viewport.queue_free()
