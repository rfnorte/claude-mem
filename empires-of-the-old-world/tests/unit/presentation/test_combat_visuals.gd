extends GutTest
## Team colours and the combat overlay's pure helpers (COMBAT.md §9).


func test_team_colour_repaints_only_the_baked_blue_keeping_its_shading() -> void:
	var red: Color = TeamColours.colour_of(2)
	assert_eq(TeamColours.recolour(TeamColours.BAKED, red), red, "middle tone becomes the team colour")
	var dark: Color = TeamColours.recolour(Color("2a4580"), red)
	var light: Color = TeamColours.recolour(Color("5a80c8"), red)
	assert_lt(dark.r, red.r, "dark tone stays darker")
	assert_gt(light.r, red.r, "light tone stays lighter")
	for kept: Color in [Color("b8bec6"), Color("6b5236"), Color("e0ac7e"), Color("3a2a1c"), Color("5ad04a")]:
		assert_eq(TeamColours.recolour(kept, red), kept, "not team colour: %s" % kept.to_html())


func test_every_player_has_a_distinct_colour_and_nature_none() -> void:
	var seen: Array[Color] = []
	for player: int in range(1, TeamColours.COLOURS.size() + 1):
		assert_false(seen.has(TeamColours.colour_of(player)))
		seen.append(TeamColours.colour_of(player))
	assert_eq(TeamColours.colour_of(0), Color.WHITE)
	assert_null(TeamColours.material_for(0), "animals keep their colours")
	assert_same(TeamColours.material_for(3), TeamColours.material_for(3), "one shared material per player")


func test_bar_colour_follows_the_hit_points_left() -> void:
	assert_eq(CombatOverlay.bar_colour(1.0), CombatOverlay.HEALTHY)
	assert_eq(CombatOverlay.bar_colour(0.4), CombatOverlay.HURT)
	assert_eq(CombatOverlay.bar_colour(0.1), CombatOverlay.CRITICAL)


func test_missiles_fly_on_an_arc_from_the_shooter_to_the_target() -> void:
	var launch: Vector2 = Vector2(2.0, 2.0)
	var aim: Vector2 = Vector2(8.0, 2.0)
	var start: Vector2 = CombatOverlay.missile_point(launch, aim, launch)
	var middle: Vector2 = CombatOverlay.missile_point(launch, aim, launch.lerp(aim, 0.5))
	var end: Vector2 = CombatOverlay.missile_point(launch, aim, aim)
	assert_almost_eq(start.y, IsoMath.logic_to_iso(launch).y - CombatOverlay.SHOT_HEIGHT, 0.01, "released at shoulder height")
	assert_almost_eq(end, IsoMath.logic_to_iso(aim), Vector2(0.01, 0.01), "lands on the target")
	var straight: Vector2 = IsoMath.logic_to_iso(launch.lerp(aim, 0.5))
	assert_lt(middle.y, straight.y - CombatOverlay.SHOT_HEIGHT * 0.5, "arcs above the straight line")
