class_name UnitVisuals
extends RefCounted
## Sprite layout of the unit placeholder atlases (one PNG per visual_id, e.g.
## assets/placeholders/villager.png), shared by the views and by the art
## generator (ART_GUIDELINES §4.2):
## 48x48 frames, feet at FEET; one row per drawn direction (S, SW, W, NW, N),
## the other three directions are mirrored; columns = 4 idle + 8 walk frames.

enum Row { S, SW, W, NW, N }
enum Anim { IDLE, WALK }

const ATLAS_PATH: String = "res://assets/placeholders/villager.png"
## visual_id (UnitDef) -> atlas; unknown ids fall back to ATLAS_PATH.
const ATLASES: Dictionary[StringName, String] = {
	&"villager": ATLAS_PATH,
	&"deer": "res://assets/placeholders/deer.png",
	&"militia": "res://assets/placeholders/militia.png",
	&"spearman": "res://assets/placeholders/spearman.png",
	&"archer": "res://assets/placeholders/archer.png",
	&"skirmisher": "res://assets/placeholders/skirmisher.png",
	&"scout": "res://assets/placeholders/scout.png",
	&"knight": "res://assets/placeholders/knight.png",
	&"ram": "res://assets/placeholders/ram.png",
	&"catapult": "res://assets/placeholders/catapult.png",
	&"skutatos": "res://assets/placeholders/skutatos.png",
	&"ulfhednar": "res://assets/placeholders/ulfhednar.png",
	&"steppe_rider": "res://assets/placeholders/steppe_rider.png",
	&"ji_halberdier": "res://assets/placeholders/ji_halberdier.png",
	&"horse_archer": "res://assets/placeholders/horse_archer.png",
	&"toxotes": "res://assets/placeholders/toxotes.png",
	&"skald": "res://assets/placeholders/skald.png",
	&"yam_courier": "res://assets/placeholders/yam_courier.png",
	&"thunderclap_bomb": "res://assets/placeholders/thunderclap_bomb.png",
}
## F8: visuals whose portrait frames the machine from the ground up at 1×
## (UIPortraitArt) instead of a doubled bust of the rider or soldier.
const MACHINE_PORTRAITS: Array[StringName] = [&"ram", &"catapult", &"thunderclap_bomb"]
const FRAME_SIZE: Vector2i = Vector2i(48, 48)
## Pixel of the frame that stands on the logical position.
const FEET: Vector2i = Vector2i(24, 42)
const IDLE_FRAMES: int = 4
const IDLE_FPS: float = 6.0
const WALK_FRAMES: int = 8
const WALK_FPS: float = 12.0
const COLUMNS: int = IDLE_FRAMES + WALK_FRAMES
const ATLAS_SIZE: Vector2i = Vector2i(FRAME_SIZE.x * COLUMNS, FRAME_SIZE.y * 5)
## Screen-space octants (0 = east, clockwise with y down) -> [row, mirrored].
const OCTANTS: Array[Vector2i] = [
	Vector2i(Row.W, 1), Vector2i(Row.SW, 1), Vector2i(Row.S, 0), Vector2i(Row.SW, 0),
	Vector2i(Row.W, 0), Vector2i(Row.NW, 0), Vector2i(Row.N, 0), Vector2i(Row.NW, 1),
]
## Half-size of the clickable box above the feet (selection picking).
const PICK_HALF_WIDTH: float = 9.0
const PICK_HEIGHT: float = 28.0


static func atlas_path(visual_id: StringName) -> String:
	return ATLASES.get(visual_id, ATLAS_PATH)


static func frame_count(animation: Anim) -> int:
	return IDLE_FRAMES if animation == Anim.IDLE else WALK_FRAMES


static func fps(animation: Anim) -> float:
	return IDLE_FPS if animation == Anim.IDLE else WALK_FPS


static func frame_rect(row: Row, animation: Anim, frame: int) -> Rect2i:
	var column: int = (frame % IDLE_FRAMES) if animation == Anim.IDLE else IDLE_FRAMES + (frame % WALK_FRAMES)
	return Rect2i(Vector2i(column, row) * FRAME_SIZE, FRAME_SIZE)


## Row and mirroring (x = Row, y = 1 when flipped) for a direction in screen space.
static func facing_for(screen_direction: Vector2) -> Vector2i:
	var octant: int = posmod(roundi(screen_direction.angle() / (PI / 4.0)), 8)
	return OCTANTS[octant]


## Clickable rectangle (world pixels) of a unit whose feet are at `feet`.
static func pick_rect(feet: Vector2) -> Rect2:
	return Rect2(feet.x - PICK_HALF_WIDTH, feet.y - PICK_HEIGHT, PICK_HALF_WIDTH * 2.0, PICK_HEIGHT + 4.0)
