extends GutTest
## F8 layout of the match HUD at the four reference resolutions (ADR-056): on
## the logical canvas each one gets (integer UI scale), the top bar, minimap,
## selection panel and command grid stay inside the screen and never overlap,
## and the technology tree fits when opened.

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]


func _hud_on_canvas(resolution: Vector2i) -> MatchHud:
	var scale: float = DisplayMath.auto_ui_scale(resolution.y)
	var canvas: Control = Control.new()
	canvas.size = DisplayMath.logical_ui_size(Vector2(resolution), scale)
	add_child_autofree(canvas)
	var hud: MatchHud = MatchHud.new()
	canvas.add_child(hud)
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32), PlayerState.FIRST_AGE)
	var centre: Building = CombatFixture.building(sim, CombatFixture.TOWN_CENTER, CombatFixture.PLAYER, Vector2i(10, 10))
	hud.resource_bar.set_player(sim.world.get_player(CombatFixture.PLAYER), sim.world)
	hud.minimap.set_world(sim.world)
	hud.selection_panel.set_world(sim.world)
	hud.command_panel.set_world(sim.world, CombatFixture.PLAYER)
	hud.tech_tree_panel.set_world(sim.world, CombatFixture.PLAYER)
	hud.selection_panel.show_selection(PackedInt32Array(), centre.id)
	hud.command_panel.show_selection(PackedInt32Array(), centre.id)
	hud.set_idle_villagers(3)
	return hud


func test_hud_panels_fit_and_do_not_overlap_at_every_resolution() -> void:
	for resolution: Vector2i in RESOLUTIONS:
		var hud: MatchHud = _hud_on_canvas(resolution)
		await wait_process_frames(3)
		var screen: Rect2 = Rect2(Vector2.ZERO, (hud.get_parent() as Control).size)
		var top: Rect2 = (hud.resource_bar.get_parent().get_parent() as Control).get_global_rect()
		var panels: Dictionary[String, Rect2] = {
			"minimap": (hud.minimap.get_parent() as Control).get_global_rect(),
			"idle": hud.idle_button.get_global_rect(),
			"selection": hud.selection_panel.get_global_rect(),
			"commands": hud.command_panel.get_global_rect(),
		}
		var label: String = "%dx%d" % [resolution.x, resolution.y]
		assert_true(screen.encloses(top), "%s: top bar on screen" % label)
		for part: String in panels:
			var rect: Rect2 = panels[part]
			assert_true(screen.encloses(rect), "%s: %s on screen (%s in %s)" % [label, part, rect, screen])
			assert_false(rect.intersects(top), "%s: %s clear of the top bar" % [label, part])
		assert_false(panels["selection"].intersects(panels["commands"]), "%s: selection | commands" % label)
		assert_false(panels["selection"].intersects(panels["minimap"]), "%s: minimap | selection" % label)
		hud.tech_tree_panel.toggle()
		await wait_process_frames(2)
		assert_true(screen.encloses(hud.tech_tree_panel.get_global_rect()), "%s: tech tree fits" % label)
		hud.get_parent().queue_free()
		await wait_process_frames(1)
