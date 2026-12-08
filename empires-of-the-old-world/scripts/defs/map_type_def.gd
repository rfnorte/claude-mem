class_name MapTypeDef
extends Resource
## A free-battle map type (GDD §10, F10): the parameters the MapGenerator turns
## into a point-symmetric map (TypedMapBuilder). One file per type in
## data/maps/templates/<template name>.tres; the code knows only generic
## features (noise thresholds, a river with fords, forest rings around the
## starts, a guaranteed passage between them), never a specific map.

@export var id: StringName = &""
@export var name_key: String = ""
@export var description_key: String = ""
## Civilization the map slightly favours (shown in the set-up screen; no rule uses it).
@export var favoured_civ: StringName = &""

@export_group("Terrain")
## Noise frequencies (cycles per cell) of the elevation and moisture fields.
@export var elevation_frequency: float = 0.035
@export var moisture_frequency: float = 0.05
## Thresholds on noise in [-1, 1] (same meaning as the continental map).
@export var water_below: float = -0.30
@export var shore_below: float = -0.22
@export var mountain_above: float = 0.40
@export var foothill_above: float = 0.32
@export var forest_above: float = 0.20
@export var dry_below: float = -0.35

@export_group("Objects")
## Chance per cell of a lone rock and of a lone tree.
@export var rock_chance: float = 0.006
@export var tree_chance: float = 0.0
## One object of each kind per this many cells (0 = none).
@export var cells_per_boulder: int = 1400
@export var cells_per_outcrop: int = 3500
@export var cells_per_gold_mine: int = 1800
@export var cells_per_stone_mine: int = 2400

@export_group("Features")
## River across the map between the two starts (cells wide; 0 = none).
@export var river_width: int = 0
## Amplitude (cells) and wavelength (cells) of the river's bends.
@export var river_meander: float = 0.0
@export var river_wavelength: float = 48.0
## Fords: walkable sand crossings, one at the centre and the rest in mirrored pairs.
@export var ford_count: int = 0
@export var ford_width: int = 5
@export var ford_spacing: float = 30.0
## Forest ring around each start (radius and thickness in cells; 0 = none).
@export var start_ring_radius: int = 0
@export var start_ring_thickness: int = 0
## Open buildable ground kept around each start (cells).
@export var start_clearing: int = 9
## Width of the always-walkable passage joining the two starts (cells).
@export var passage_width: int = 3


func has_river() -> bool:
	return river_width > 0


func has_start_ring() -> bool:
	return start_ring_radius > 0 and start_ring_thickness > 0
