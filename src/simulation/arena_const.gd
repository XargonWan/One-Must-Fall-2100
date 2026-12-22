## Arena constants (OpenOMF src/game/objects/arena_constraints.h, src/game/scenes/arena.c; MIT).
class_name ArenaConst
extends RefCounted

const LEFT_WALL: int = 20
const RIGHT_WALL: int = 300
const FLOOR: int = 190
const LEFT_WALL_PT: int = 0x1400
const RIGHT_WALL_PT: int = 0x12c00
const FLOOR_PT: int = 0xbe00
const HAR1_START_POS: int = 110
const HAR2_START_POS: int = 210
const CROSSFADE_TICKS: int = 30
const WALL_SLAM_TOLERANCE_DEFAULT: int = 7
const NATIVE_W: int = 320
const NATIVE_H: int = 200

enum { FACE_LEFT = -1, FACE_NONE = 0, FACE_RIGHT = 1 }
enum { WALL_HIT_NONE = -1, WALL_HIT_LEFT = 0, WALL_HIT_RIGHT = 1 }
enum { GROUP_UNKNOWN = 0x1, GROUP_HAR = 0x2, GROUP_SCRAP = 0x4, GROUP_PROJECTILE = 0x8, GROUP_HAZARD = 0x10, GROUP_ANNOUNCEMENT = 0x20 }
enum { LAYER_HAR = 0x02, LAYER_HAR1 = 0x04, LAYER_HAR2 = 0x08, LAYER_SCRAP = 0x10, LAYER_PROJECTILE = 0x20, LAYER_HAZARD = 0x40 }
enum { FLAG_NEXT_ANIM_ON_OWNER_HIT = 0x1, FLAG_NEXT_ANIM_ON_ENEMY_HIT = 0x2, FLAG_MC = 0x4 }
enum { FLIP_NONE = 0, FLIP_HORIZONTAL = 1, FLIP_VERTICAL = 2 }

# controller/controller.h action bits
const ACT_NONE: int = 0x00
const ACT_STOP: int = 0x01
const ACT_KICK: int = 0x02
const ACT_PUNCH: int = 0x04
const ACT_UP: int = 0x08
const ACT_DOWN: int = 0x10
const ACT_LEFT: int = 0x20
const ACT_RIGHT: int = 0x40
const ACT_MASK_DIRS: int = 0x78
