extends GutTest
## Civilizations and research inside the real match scene (CIVILIZATIONS.md §6):
## both players get the civilizations of the request, the resource bar shows
## the civilization and the age, the village hall offers the age advance with
## what it is missing, research buttons queue technologies (the queue shows
## them with progress), the messages of a new age, the technology tree panel,
## the civilization choice in the main menu and the per-architecture building art.

const MAIN_SCENE: PackedScene = preload("res://scenes/boot/main.tscn")
const PLAYER: int = GameSession.PLAYER

var _root: GameRoot
var _original_request: MapRequest
var _original_randomize: bool
var _original_console: bool


func before_all() -> void:
	_original_console = Log.console_enabled
	Log.console_enabled = false
	_original_request = GameManager.map_request
	_original_randomize = GameManager.randomize_map_seed
	GameManager.randomize_map_seed = false


func after_all() -> void:
	Log.console_enabled = _original_console
	GameManager.map_request = _original_request
	GameManager.randomize_map_seed = _original_randomize


func before_each() -> void:
	GameManager.map_request = MapRequest.new(MapRequest.Template.FLAT, Vector2i(48, 48), 5).without_ai()
	GameManager.reset_to_boot()
	GameManager.quit_handler = func(_code: int) -> void: pass
	_root = MAIN_SCENE.instantiate() as GameRoot
	add_child_autofree(_root)


func after_each() -> void:
	GameManager.reset_to_boot()
	get_tree().paused = false


func _start() -> void:
	_root.get_main_menu().new_game_button.pressed.emit()
	await wait_process_frames(2)


func _session() -> GameSession:
	return GameManager.get_session()


func _world() -> World:
	return _session().simulation.world


func _hud() -> PlaceholderMatchHud:
	return _session().get_hud()


func _select(building: Building) -> CommandPanel:
	_session().get_selection().model.select_building(building.id)
	_session().update_stats()
	return _hud().command_panel


func test_main_menu_choice_reaches_the_match() -> void:
	var menu: MainMenu = _root.get_main_menu()
	assert_eq(menu.player_civ_option.get_item_text(menu.player_civ_option.selected), "CIV_BYZANTINE", "default")
	menu.player_civ_option.select(3)
	menu.player_civ_option.item_selected.emit(3)
	var chosen: StringName = GameManager.map_request.player_civ
	assert_eq(chosen, World.load_civ_defs().ids()[2], "the menu writes the request")
	await _start()
	assert_eq(_world().get_player(PLAYER).civ, chosen)
	assert_eq(_session().spawn_army(Vector2i(30, 30), 1, GameSession.ENEMY).size(), 1)
	assert_eq(_world().get_player(GameSession.ENEMY).civ, GameManager.map_request.enemy_civ, "the opponent's civilization")


func test_resource_bar_age_and_village_hall_research() -> void:
	await _start()
	_session().update_stats()
	assert_eq(_hud().resource_bar.get_age_text(), "%s · %s" % [tr("CIV_BYZANTINE"), tr("HUD_AGE") % tr("AGE_FOUNDATION")])
	var centre: Building = _session().setup.town_center
	var panel: CommandPanel = _select(centre)
	var advance: Button = panel.get_research_button(&"age.expansion")
	assert_not_null(advance, "the village hall offers the next age")
	assert_not_null(panel.get_research_button(&"age.empire"), "later ages are shown with their requirement")
	assert_true(advance.disabled)
	assert_string_contains(advance.tooltip_text, tr("REQUIRES_BUILDINGS") % [0, 2])
	assert_string_contains(panel.get_research_button(&"age.empire").tooltip_text, tr("REQUIRES_AGE") % tr("AGE_EXPANSION"))


func test_research_from_the_panel_and_the_new_age_message() -> void:
	await _start()
	var world: World = _world()
	var player: PlayerState = world.get_player(PLAYER)
	player.stock.add_all({&"food": 2000, &"wood": 2000, &"gold": 2000} as Dictionary[StringName, int])
	world.add_building(world.map.obstacle_defs.get_by_id(&"building.mill") as BuildingDef, PLAYER, Vector2i(36, 36), true)
	world.add_building(world.map.obstacle_defs.get_by_id(&"building.barracks") as BuildingDef, PLAYER, Vector2i(36, 40), true)
	var centre: Building = _session().setup.town_center
	var panel: CommandPanel = _select(centre)
	var advance: Button = panel.get_research_button(&"age.expansion")
	assert_false(advance.disabled, "two Foundation buildings")
	advance.pressed.emit()
	_session().simulation.step(1)
	_session().update_stats()
	assert_eq(centre.queue[0], &"age.expansion")
	var queued: Array[Button] = panel.get_queue_buttons()
	assert_string_starts_with(queued[queued.size() - 1].text, tr("AGE_EXPANSION"))
	_session().simulation.step(1200)
	_session().flush_events()
	assert_eq(player.age, 2)
	assert_eq(_hud().get_message(), tr("EVENT_AGE_REACHED") % tr("AGE_EXPANSION"))
	_session().update_stats()
	assert_string_contains(_hud().resource_bar.get_age_text(), tr("AGE_EXPANSION"))


func test_technology_tree_panel() -> void:
	await _start()
	var tree: TechTreePanel = _hud().tech_tree_panel
	assert_false(tree.visible)
	_hud().resource_bar.tech_tree_requested.emit()
	assert_true(tree.visible)
	var lines: PackedStringArray = tree.get_lines()
	assert_eq(lines[0], tr("TECHTREE_TITLE") % tr("CIV_BYZANTINE"))
	var text: String = "\n".join(lines)
	assert_string_contains(text, tr("CIV_BYZANTINE_BONUS_1"))
	assert_string_contains(text, tr("UNIT_SKUTATOS"))
	assert_string_contains(text, tr("TECH_LIGHT_CAVALRY"), "the gaps are listed")
	assert_false(text.contains(tr("TECH_BLOOD_OATH")), "no other civilization's technologies")
	ResearchSystem.complete(_world(), PLAYER, &"tech.wheelbarrow")
	tree.rebuild()
	assert_string_contains("\n".join(tree.get_lines()), TechTreePanel.RESEARCHED_MARK + tr("TECH_WHEELBARROW"))
	_hud().resource_bar.tech_tree_requested.emit()
	assert_false(tree.visible, "toggles")


func test_buildings_use_their_owner_architecture() -> void:
	await _start()
	var ghost: PlacementGhost = _session().get_world_view().get_placement_ghost()
	assert_eq(ghost.texture.resource_path, BuildingVisuals.atlas_path(&"byzantine"))
	var centre: Building = _session().setup.town_center
	var node: Node = _session().get_world_view().find_child("town_center_*", true, false)
	assert_not_null(node, "the village hall is drawn")
	var sprite: Sprite2D = node.get_child(0) as Sprite2D if node.get_child_count() > 0 else node as Sprite2D
	assert_eq(sprite.texture.resource_path, BuildingVisuals.atlas_path(&"byzantine"))
	assert_eq(centre.def.max_hp, 2880, "and their civilization's bonuses")
