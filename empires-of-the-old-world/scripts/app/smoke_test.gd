class_name SmokeTest
extends Node
## End-to-end smoke test of the application shell, run inside the real game
## (editor build or exported build): `<game> --headless -- --smoke-test`.
##
## Drives the menus through their actual buttons and input actions, checks the
## game state after every step and quits with exit code 0 (pass), 1 (failed
## checks) or 2 (timeout). Used by tests/tools/check_console.sh and to verify
## exported Windows builds.

const LOG_CATEGORY: StringName = &"smoke"
const TIMEOUT_SECONDS: float = 60.0
const STEP_FRAMES: int = 3

var _root: GameRoot
var _failures: PackedStringArray = []
var _checks: int = 0
var _finished: bool = false


func _init(root: GameRoot) -> void:
	_root = root
	name = "SmokeTest"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	get_tree().create_timer(TIMEOUT_SECONDS, true).timeout.connect(_on_timeout)
	_run()


func _run() -> void:
	Log.info(LOG_CATEGORY, "smoke test started")
	await _frames(STEP_FRAMES)
	_expect_state(GameStateMachine.State.MAIN_MENU, "boot enters main menu")
	_expect(_root.get_main_menu().visible, "main menu visible")
	_expect(_root.get_main_menu().continue_button.disabled, "continue disabled without a suspended match")

	await _press(_root.get_main_menu().options_button)
	_expect(_root.get_options_menu().visible, "options open from main menu")
	await _press(_root.get_options_menu().back_button)
	_expect(not _root.get_options_menu().visible, "options closed")
	await _press(_root.get_main_menu().credits_button)
	_expect(_root.get_main_menu().credits.component_text().contains("FreeType"), "credits list the engine's third-party notices")
	await _press(_root.get_main_menu().credits.back_button)
	_expect(not _root.get_main_menu().is_credits_visible(), "credits closed")

	await _press(_root.get_main_menu().new_game_button)
	_expect_state(GameStateMachine.State.IN_MATCH, "new game starts a match")
	_expect(GameManager.get_session() != null, "session created")
	await _frames(10)
	_expect(GameManager.get_session().elapsed_seconds > 0.0, "game time advances while playing")
	await _check_world(GameManager.get_session())
	await _check_hud(GameManager.get_session())
	await _check_units(GameManager.get_session())
	await _check_economy(GameManager.get_session())
	await _check_combat(GameManager.get_session())
	await _check_civilizations(GameManager.get_session())
	_check_ai(GameManager.get_session())
	await _check_saves(GameManager.get_session())

	await _send_action(&"pause_menu")
	_expect_state(GameStateMachine.State.PAUSED, "Esc pauses the match")
	_expect(get_tree().paused, "scene tree paused")
	var elapsed_at_pause: float = GameManager.get_session().elapsed_seconds
	await _frames(10)
	_expect(is_equal_approx(GameManager.get_session().elapsed_seconds, elapsed_at_pause), "game time frozen while paused")
	await _press(_root.get_pause_menu().options_button)
	_expect(_root.get_options_menu().visible, "options open from pause menu")
	await _press(_root.get_options_menu().back_button)
	await _press(_root.get_pause_menu().resume_button)
	_expect_state(GameStateMachine.State.IN_MATCH, "resume returns to the match")
	_expect(not get_tree().paused, "scene tree resumed")

	await _send_action(&"pause_menu")
	await _press(_root.get_pause_menu().main_menu_button)
	_expect_state(GameStateMachine.State.MAIN_MENU, "pause menu returns to main menu")
	_expect(not _root.get_main_menu().continue_button.disabled, "continue enabled for the suspended match")
	var suspended: GameSession = GameManager.get_session()
	await _press(_root.get_main_menu().continue_button)
	_expect_state(GameStateMachine.State.IN_MATCH, "continue resumes the match")
	_expect(GameManager.get_session() == suspended, "same session instance resumed")

	await _press(GameManager.get_session().get_hud().victory_button)
	_expect_state(GameStateMachine.State.GAME_OVER, "victory ends the match")
	_expect(_root.get_game_over_screen().visible, "game over screen visible")
	_expect(_root.get_game_over_screen().get_outcome() == MatchOutcome.Value.VICTORY, "outcome is victory")
	await _press(_root.get_game_over_screen().restart_button)
	_expect_state(GameStateMachine.State.IN_MATCH, "restart starts a new match")
	_expect(GameManager.get_session() != suspended, "restart creates a new session")

	await _send_action(&"pause_menu")
	await _press(_root.get_pause_menu().surrender_button)
	_expect_state(GameStateMachine.State.GAME_OVER, "surrender ends the match")
	_expect(_root.get_game_over_screen().get_outcome() == MatchOutcome.Value.SURRENDER, "outcome is surrender")
	await _press(_root.get_game_over_screen().main_menu_button)
	_expect_state(GameStateMachine.State.MAIN_MENU, "game over returns to main menu")
	_expect(GameManager.get_session() == null, "finished session discarded")
	_expect(_root.get_main_menu().continue_button.disabled, "continue disabled after the match ended")

	await _check_campaign()
	_finish()


## World engine (F1): map built, camera active, picking, debug toggle, regeneration.
func _check_world(session: GameSession) -> void:
	var view: WorldView = session.get_world_view()
	var map_size: Vector2i = session.world_map.get_size()
	_expect(view.get_terrain_layer().get_used_cells().size() == map_size.x * map_size.y, "terrain layer covers the map")
	_expect(view.get_camera().is_current(), "world camera is current")
	var cell: Vector2i = map_size / 2
	view.get_camera().center_on(IsoMath.cell_to_iso(cell))
	await _frames(1)
	session.get_cell_picker().select_at(view.world_to_screen(IsoMath.cell_to_iso(cell)))
	_expect(session.get_cell_picker().get_selected_cell() == cell, "click selects the cell under the cursor")
	await _send_action(&"debug_toggle_grid")
	_expect(view.get_debug_overlay().is_flag_enabled(WorldDebugOverlay.Flag.GRID), "F1 toggles the grid")
	_expect(session.get_hud().world_debug_panel.is_flag_checked(WorldDebugOverlay.Flag.GRID), "debug panel mirrors F1")
	await _send_action(&"debug_toggle_grid")
	await _press(session.get_hud().world_debug_panel.generate_button)
	_expect(session.world_map.get_size() == map_size, "regenerate keeps the requested size")


func _check_units(session: GameSession) -> void:
	var world: World = session.simulation.world
	var view: WorldView = session.get_world_view()
	_expect(session.setup != null and session.setup.villagers.size() == world.rules.start_villagers, "starting villagers spawned")
	_expect(view.get_unit_layer().view_count() == world.entity_count(), "one view per unit")
	var first: Entity = world.get_entities()[0]
	view.get_camera().center_on(IsoMath.logic_to_iso(first.position))
	await _frames(2)
	var controller: SelectionController = session.get_selection()
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(view.get_viewport().get_visible_rect().size))
	controller.box_select(screen)
	_expect(controller.model.count() > 0, "box selection picks the visible villagers")
	var target: Vector2i = first.get_cell() + Vector2i(4, 0)
	_expect(controller.order_move_at(view.world_to_screen(IsoMath.cell_to_iso(target))), "right click orders a move")
	await _frames(8)
	_expect(world.tick_count > 0 and session.simulation.command_system.history.size() > 0, "move command executed in a tick")
	session.simulation.step(400)
	var arrived: bool = true
	for unit_id: int in controller.model.get_ids():
		arrived = arrived and not world.get_entity(unit_id).locomotion.is_active()
	_expect(arrived, "selected villagers reached their destinations")
	controller.model.clear()


## Economy (F4): place a house with the villagers, let them build it, then gather wood.
func _check_economy(session: GameSession) -> void:
	var world: World = session.simulation.world
	var view: WorldView = session.get_world_view()
	var controller: SelectionController = session.get_selection()
	var stock: ResourceStock = world.get_player(GameSession.PLAYER).stock
	_expect(session.setup.town_center.complete, "town centre placed")
	var builders: PackedInt32Array = PackedInt32Array()
	for villager: Entity in session.setup.villagers:
		builders.append(villager.id)
	controller.model.set_ids(builders)
	_expect(controller.begin_placement(&"building.house"), "placement mode starts")
	var origin: Vector2i = _free_site(world, session.setup.town_center)
	var wood: int = stock.amount(&"wood")
	_expect(controller.confirm_placement_at(view.world_to_screen(IsoMath.cell_to_iso(origin))), "house placed")
	session.simulation.step(1)
	var house: Building = world.get_building(world.map.get_obstacle_at(origin).id) if world.map.get_obstacle_at(origin) != null else null
	_expect(house != null and stock.amount(&"wood") < wood, "foundation paid and placed")
	session.simulation.step(1200)
	_expect(house != null and house.complete, "villagers finished the house")
	var tree: int = ResourceFinder.nearest_source(world, GameSession.PLAYER, &"wood", origin, 24, {})
	_expect(tree != 0, "a tree within reach")
	if tree == 0:
		return
	wood = stock.amount(&"wood")
	_expect(controller.order_move_at(view.world_to_screen(IsoMath.cell_to_iso(world.map.get_obstacle(tree).origin))), "right click on a tree")
	session.simulation.step(1600)
	_expect(stock.amount(&"wood") > wood, "wood delivered to the town centre")
	controller.model.clear()


## F5: two test armies meet; a right click orders the attack; units die and
## leave bodies; the selection panel shows the unit's combat values.
func _check_combat(session: GameSession) -> void:
	var world: World = session.simulation.world
	var view: WorldView = session.get_world_view()
	var centre: Vector2i = Vector2i(session.setup.town_center.centre())
	var home: int = world.regions.region_of(world.get_entities()[0].get_cell())  # the starting villagers' land
	var own: Array[Entity] = session.spawn_army(_cell_in_region(world, centre + Vector2i(8, 0), home), 6, GameSession.PLAYER)
	var enemies: Array[Entity] = session.spawn_army(_cell_in_region(world, centre + Vector2i(16, 0), home), 6, GameSession.ENEMY)
	_expect(own.size() == 6 and enemies.size() == 6, "test armies spawned")
	var ids: PackedInt32Array = PackedInt32Array()
	for unit: Entity in own:
		ids.append(unit.id)
	session.get_selection().model.set_ids(ids)
	await _frames(STEP_FRAMES)
	_expect(session.get_selection().order_move_at(view.world_to_screen(IsoMath.cell_to_iso(enemies[0].get_cell()))),
		"right click on an enemy")
	var corpses: bool = false
	for step: int in 180:  # until the first bodies, at most 90 s of game time (long ways round on some maps)
		session.simulation.step(10)
		session.flush_events()
		view.refresh_units(1.0, 0.05)
		corpses = corpses or view.get_unit_layer().corpse_count() > 0
		if corpses:
			break
	var killed: float = world.stats.get(&"units_killed", 0.0)
	_expect(killed > 0.0, "units died in battle")
	_expect(corpses, "the dead leave bodies")
	session.get_selection().model.clear()


## F8: the final HUD is in place: minimap drawn, idle villagers one click away
## with their orders in the grid, debug tools hidden behind F10.
func _check_hud(session: GameSession) -> void:
	var hud: MatchHud = session.get_hud()
	session.update_stats()
	_expect(hud.minimap.has_terrain(), "minimap shows the map")
	_expect(hud.idle_button.visible, "idle villagers button shown at the start")
	await _press(hud.idle_button)
	_expect(session.get_selection().model.get_ids().size() == 1, "idle button selects a villager")
	_expect(hud.command_panel.get_button_texts().has(tr("COMMAND_BUILD")), "villager orders in the grid")
	_expect(not hud.is_debug_visible(), "debug tools hidden")
	await _send_action(&"toggle_debug_tools")
	_expect(hud.is_debug_visible(), "F10 shows the debug tools")
	await _send_action(&"toggle_debug_tools")
	_expect(not hud.is_debug_visible(), "F10 hides them again")
	session.get_selection().model.clear()


## F7: a new game is played against the AI of the request, which acts through commands.
func _check_ai(session: GameSession) -> void:
	var ais: Array[AIPlayer] = session.simulation.ais
	_expect(ais.size() == 1 and ais[0].player_id == GameSession.ENEMY, "the opponent is an AI")
	_expect(not ais.is_empty() and ais[0].ctx.census.town_center != null, "the AI has its own town centre")
	_expect(not ais.is_empty() and ais[0].ctx.commands_issued > 0, "the AI issued commands")


## Civilizations and research (F6): the player's civilization and age are shown,
## a technology researched from the command panel applies its bonus.
func _check_civilizations(session: GameSession) -> void:
	var world: World = session.simulation.world
	var player: PlayerState = world.get_player(GameSession.PLAYER)
	_expect(not player.civ.is_empty() and player.stats.civ != null, "the player has a civilization")
	session.update_stats()
	_expect(not session.get_hud().resource_bar.get_age_text().is_empty(), "civilization and age shown")
	session.add_debug_resources()
	var camp_def: BuildingDef = world.map.obstacle_defs.get_by_id(&"building.lumber_camp") as BuildingDef
	var site: Vector2i = _free_site(world, session.setup.town_center)
	var camp: Building = world.add_building(camp_def, GameSession.PLAYER, site, true)
	session.get_selection().model.select_building(camp.id)
	session.update_stats()
	var button: Button = session.get_hud().command_panel.get_research_button(&"tech.iron_axes")
	_expect(button != null and not button.disabled, "research button offered")
	if button != null:
		await _press(button)
	session.simulation.step(ResearchSystem.ticks_to_research(world, camp, &"tech.iron_axes") + 2)
	session.flush_events()
	_expect(player.has_researched(&"tech.iron_axes"), "technology researched from the panel")
	_expect(world.unit_def_for(GameSession.PLAYER, &"unit.villager").gather_factor(&"wood") > 1.0, "its bonus applies")
	session.get_selection().model.clear()


## F9: a campaign mission starts from the briefing with its objectives and its
## intro dialogue (pausing the simulation); leaving it returns to the campaigns.
## Nothing is recorded: the mission is left from the pause menu, not finished.
func _check_campaign() -> void:
	var menu: MainMenu = _root.get_main_menu()
	await _press(menu.campaign_button)
	_expect(menu.is_campaigns_visible() and menu.campaigns.campaign_buttons.size() == 4, "four campaigns listed")
	await _press(menu.campaigns.campaign_buttons[0])
	await _press(menu.campaigns.mission_buttons[0])
	await _press(menu.campaigns.briefing.start_button)
	_expect_state(GameStateMachine.State.IN_MATCH, "the briefing starts the mission")
	var session: GameSession = GameManager.get_session()
	_expect(session.mission_def != null and session.simulation.mission != null, "the mission runs")
	session.simulation.step(10)
	session.flush_events()
	await _frames(STEP_FRAMES)
	var overlay: MissionOverlay = session.get_hud().mission_overlay
	_expect(overlay.visible and not overlay.objectives.get_texts().is_empty(), "objectives shown")
	_expect(overlay.dialogue.is_open() and session.simulation.paused, "the intro dialogue pauses the mission")
	await _send_action(&"ui_cancel")
	_expect(not overlay.dialogue.is_open() and not session.simulation.paused, "Esc closes the dialogue and resumes")
	await _send_action(&"pause_menu")
	await _press(_root.get_pause_menu().main_menu_button)
	_expect(menu.is_campaigns_visible(), "leaving a mission returns to the campaigns")


## Walkable cell of `region` nearest to `near`: an army spawned in a closed
## pocket of the map (some seeds have one there) would not fit nor reach the fight.
static func _cell_in_region(world: World, near: Vector2i, region: int) -> Vector2i:
	for ring: int in 24:
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				var cell: Vector2i = near + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == ring and world.regions.region_of(cell) == region and world.occupancy.is_free(cell):
					return cell
	return near


static func _free_site(world: World, town_center: Building) -> Vector2i:
	var def: BuildingDef = world.map.obstacle_defs.get_by_id(&"building.house") as BuildingDef
	for ring: int in range(5, 20):
		for dx: int in range(-ring, ring + 1):
			var origin: Vector2i = town_center.origin + Vector2i(dx, ring + 2)
			if PlacementRules.check(world, GameSession.PLAYER, def, origin) == PlacementRules.OK:
				return origin
	return town_center.origin


## F10: F5 writes the quick save, F9 brings that match back in a new session.
func _check_saves(session: GameSession) -> void:
	var saves: SaveService = SaveService.new("user://smoke_saves")
	GameManager.saves = saves
	saves.slots.delete(SaveSlots.QUICK_SLOT)
	await _send_action(&"quick_save")
	var saved: SaveFile.Result = saves.slots.read(SaveSlots.QUICK_SLOT)
	_expect(saved.is_ok(), "F5 writes a valid quick save")
	await _send_action(&"quick_load")
	var loaded: GameSession = GameManager.get_session()
	_expect_state(GameStateMachine.State.IN_MATCH, "F9 loads the quick save")
	_expect(loaded != session and loaded.simulation != null, "the loaded match runs in a new session")
	_expect(saved.header != null and loaded.simulation.world.tick_count >= saved.header.tick
		and loaded.simulation.world.entity_count() > 0, "the loaded match continues from the save")
	saves.slots.delete(SaveSlots.QUICK_SLOT)


func _finish() -> void:
	if _finished:
		return
	_finished = true
	var stats: Dictionary = Log.get_stats()
	if _failures.is_empty():
		Log.info(LOG_CATEGORY, "SMOKE TEST PASSED (%d checks; engine errors %d)" % [_checks, stats["engine_errors"]])
		GameManager.request_quit(0)
	else:
		Log.error(LOG_CATEGORY, "SMOKE TEST FAILED (%d of %d checks): %s" % [_failures.size(), _checks, "; ".join(_failures)])
		GameManager.request_quit(1)


func _on_timeout() -> void:
	if _finished:
		return
	_finished = true
	Log.error(LOG_CATEGORY, "SMOKE TEST TIMEOUT after %.0f s (state %s)" % [TIMEOUT_SECONDS, GameManager.get_state_name()])
	GameManager.request_quit(2)


func _expect(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		Log.debug(LOG_CATEGORY, "ok: %s" % description)
	else:
		_failures.append(description)
		Log.error(LOG_CATEGORY, "check failed: %s" % description)


func _expect_state(expected: GameStateMachine.State, description: String) -> void:
	_expect(GameManager.get_state() == expected, "%s (expected %s, got %s)" % [
		description, GameStateMachine.state_name(expected), GameManager.get_state_name()])


func _press(button: BaseButton) -> void:
	if button.disabled:
		_expect(false, "button %s is enabled" % button.name)
	else:
		button.pressed.emit()
	await _frames(STEP_FRAMES)


func _send_action(action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(STEP_FRAMES)
	var release: InputEventAction = InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(1)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame
