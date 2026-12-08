class_name WorldDebugPanel
extends PanelContainer
## Debug controls for the isometric world: overlay toggles (mirroring F1–F7),
## test villager spawning (within the population cap unless told to ignore
## it), test armies (F5: a mixed army of the player or of an enemy, the size of
## the spawn count), test resources, navigation statistics and map regeneration
## (template, size, seed). Emits requests; owns no state besides its controls.

signal flag_toggled(flag: WorldDebugOverlay.Flag, enabled: bool)
signal regenerate_requested(request: MapRequest)
signal spawn_requested(count: int)
signal army_requested(count: int, enemy: bool)
signal resources_requested

const TEMPLATE_KEYS: PackedStringArray = ["MAP_TEMPLATE_FLAT", "MAP_TEMPLATE_TEST_PATTERN", "MAP_TEMPLATE_CONTINENTAL"]

var _syncing: bool = false

@onready var _body: VBoxContainer = %Body
@onready var _collapse_button: Button = %CollapseButton
@onready var _flag_checks: Dictionary[WorldDebugOverlay.Flag, CheckBox] = {
	WorldDebugOverlay.Flag.GRID: %GridCheck,
	WorldDebugOverlay.Flag.COORDS: %CoordsCheck,
	WorldDebugOverlay.Flag.OCCUPANCY: %OccupancyCheck,
	WorldDebugOverlay.Flag.OBSTACLES: %ObstaclesCheck,
	WorldDebugOverlay.Flag.PATHS: %PathsCheck,
	WorldDebugOverlay.Flag.RESERVATIONS: %ReservationsCheck,
	WorldDebugOverlay.Flag.REGIONS: %RegionsCheck,
}
@onready var spawn_spin: SpinBox = %SpawnSpin
@onready var spawn_button: Button = %SpawnButton
@onready var ignore_population_check: CheckBox = %IgnorePopulationCheck
@onready var _nav_stats_label: Label = %NavStatsLabel
@onready var template_option: OptionButton = %TemplateOption
@onready var size_option: OptionButton = %SizeOption
@onready var seed_spin: SpinBox = %SeedSpin
@onready var random_seed_button: Button = %RandomSeedButton
@onready var generate_button: Button = %GenerateButton
@onready var _stats_label: Label = %StatsLabel

var own_army_button: Button = null
var enemy_army_button: Button = null
var resources_button: Button = null
## The request shown last (its civilizations and opponent carry over).
var _shown: MapRequest = MapRequest.new()


func _ready() -> void:
	for flag: WorldDebugOverlay.Flag in _flag_checks:
		_flag_checks[flag].toggled.connect(_on_flag_check_toggled.bind(flag))
	_collapse_button.toggled.connect(_on_collapse_toggled)
	random_seed_button.pressed.connect(_on_random_seed_pressed)
	generate_button.pressed.connect(_on_generate_pressed)
	spawn_button.pressed.connect(func() -> void: spawn_requested.emit(int(spawn_spin.value)))
	_add_combat_row()
	seed_spin.max_value = MapRequest.MAX_SEED
	_populate_choices()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		var selected: int = template_option.selected
		_populate_choices()
		template_option.select(selected)


## Reflects an overlay flag without emitting flag_toggled.
func set_flag(flag: WorldDebugOverlay.Flag, enabled: bool) -> void:
	_syncing = true
	_flag_checks[flag].button_pressed = enabled
	_syncing = false


func set_collapsed(collapsed: bool) -> void:
	_collapse_button.button_pressed = collapsed


func is_flag_checked(flag: WorldDebugOverlay.Flag) -> bool:
	return _flag_checks[flag].button_pressed


## Shows the parameters of the current map.
func set_request(request: MapRequest) -> void:
	_shown = request.duplicate_request()
	template_option.select(request.template)
	var size_index: int = MapRequest.SIZE_PRESETS.find(request.size.x)
	if request.size.x != request.size.y or size_index < 0:
		size_option.add_item("%d×%d" % [request.size.x, request.size.y])
		size_option.set_item_metadata(size_option.item_count - 1, request.size)
		size_index = size_option.item_count - 1
	size_option.select(size_index)
	seed_spin.value = request.rng_seed


## True when debug spawning may exceed the population cap.
func ignores_population() -> bool:
	return ignore_population_check.button_pressed


func set_stats(text: String) -> void:
	_stats_label.text = text


func set_nav_stats(text: String) -> void:
	_nav_stats_label.text = text


func get_nav_stats() -> String:
	return _nav_stats_label.text


## Request built from the current control values.
## The map chosen in the panel, keeping the civilizations and the opponent of
## the request shown last (set_request).
func build_request() -> MapRequest:
	var map_size: Vector2i = size_option.get_item_metadata(size_option.selected)
	var request: MapRequest = _shown.duplicate_request()
	request.template = template_option.selected as MapRequest.Template
	request.size = map_size
	request.rng_seed = int(seed_spin.value)
	return request


func _add_combat_row() -> void:
	var spawn_row: Control = spawn_button.get_parent() as Control
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ArmyRow"
	spawn_row.add_sibling(row)
	own_army_button = _row_button(row, "DEBUG_ARMY_OWN", func() -> void: army_requested.emit(int(spawn_spin.value), false))
	enemy_army_button = _row_button(row, "DEBUG_ARMY_ENEMY", func() -> void: army_requested.emit(int(spawn_spin.value), true))
	resources_button = _row_button(row, "DEBUG_RESOURCES", resources_requested.emit)


static func _row_button(row: HBoxContainer, key: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = key
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _populate_choices() -> void:
	template_option.clear()
	for key: String in TEMPLATE_KEYS:
		template_option.add_item(tr(key))
	if size_option.item_count == 0:
		for preset: int in MapRequest.SIZE_PRESETS:
			size_option.add_item("%d×%d" % [preset, preset])
			size_option.set_item_metadata(size_option.item_count - 1, Vector2i(preset, preset))


func _on_flag_check_toggled(enabled: bool, flag: WorldDebugOverlay.Flag) -> void:
	if not _syncing:
		flag_toggled.emit(flag, enabled)


func _on_collapse_toggled(collapsed: bool) -> void:
	_body.visible = not collapsed
	_collapse_button.text = "+" if collapsed else "−"


func _on_random_seed_pressed() -> void:
	seed_spin.value = randi_range(0, MapRequest.MAX_SEED)


func _on_generate_pressed() -> void:
	regenerate_requested.emit(build_request())
