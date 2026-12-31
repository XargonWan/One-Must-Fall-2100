## 3D bay backdrop + robot in ONE SubViewport (docs/design/BAY_3D.md). 320x200 logical frame at 4x, orthographic,
## 1 px = 0.05 m (same convention as ArenaView3D), so the robot keeps the screen position/scale of the 2D bay screen.
## On by default; `--bay3d=on|off` or Settings "BAY 3D" (graphics/bay3d). Falls back to the 2D bay if the scene is missing.
class_name BayView3D
extends SubViewport

const SCENE: String = "res://scenes/bay/bay_3d.tscn"
const PX: float = 0.05
const LOGICAL: Vector2 = Vector2(320, 200)

var bay: Node3D
var cam: Camera3D
var robot_root: Node3D


static func flag_enabled(args: PackedStringArray = OS.get_cmdline_user_args(), use_setting: bool = true) -> bool:
	var on: bool = true
	var seen: bool = false
	for a: String in args:
		if a == "--bay3d" or a == "--bay3d=on":
			on = true
			seen = true
		elif a == "--bay3d=off":
			on = false
			seen = true
	if not seen and use_setting:
		var loop: SceneTree = Engine.get_main_loop() as SceneTree
		if loop != null and loop.root.has_node("Settings"):
			on = bool(loop.root.get_node("Settings").get_value("graphics/bay3d"))
	return on


static func has_scene() -> bool:
	return ResourceLoader.exists(SCENE)


## True when the 3D bay is wanted and available (else the caller draws the 2D bay picture).
static func active() -> bool:
	return flag_enabled() and has_scene()


func _init() -> void:
	size = Vector2i(1280, 800)
	own_world_3d = true
	transparent_bg = true
	var st: Node = SettingsRef.node()
	if st != null:
		st.configure_viewport(self)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = LOGICAL.y * PX
	cam.near = 0.05
	cam.far = 100.0
	cam.position = Vector3(0, 0, 40)
	add_child(cam)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.6, 0.5)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if st != null:
		st.configure_environment(env)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	robot_root = Node3D.new()
	robot_root.name = "Robot"
	add_child(robot_root)
	var ps: PackedScene = load(SCENE) as PackedScene if has_scene() else null
	if ps != null:
		bay = ps.instantiate() as Node3D
		add_child(bay)


## Moves the posed robot of `stage` (HarStage3D in the repair pose) into this world at the logical rect `body`
## (head top..feet of the sprite; the same rect the 2D screen scales the stage picture to).
func host_robot(stage: HarStage3D, body: Rect2, x_comp: float = 1.0) -> void:
	stage.release_to(robot_root, body, PX, LOGICAL, x_comp)


## Lands the bay picture on the screen area the 2D bay picture covers (HoloLayout cover map) although the 3D frame is
## drawn with the layout's uniform map: `frame` = screen rect of the whole 320x200 logical frame, `cover` = screen rect of the BK room.
func set_backdrop_from_screen(frame: Rect2, cover: Rect2) -> void:
	if bay == null or not bay.has_method("set_backdrop_map"):
		return
	var u: float = frame.size.x / LOGICAL.x
	bay.call("set_backdrop_map", (cover.position - frame.position) / u, cover.size.x / LOGICAL.x / u)
