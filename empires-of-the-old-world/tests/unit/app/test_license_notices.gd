extends GutTest
## LicenseNotices (F11): the engine's third-party notices shipped in the
## credits screen and in THIRD_PARTY_LICENSES.txt of the release package.


func test_components_name_every_engine_component_with_its_licence() -> void:
	var lines: PackedStringArray = LicenseNotices.components()
	assert_eq(lines.size(), Engine.get_copyright_info().size())
	assert_true(lines[0].begins_with("Godot Engine — © "), lines[0])
	assert_string_contains(lines[0], "(Expat)")


func test_full_text_holds_the_godot_licence_and_every_licence_text() -> void:
	var text: String = LicenseNotices.full_text()
	assert_string_contains(text, LicenseNotices.engine_license())
	for license_name: String in Engine.get_license_info():
		assert_string_contains(text, "== %s ==" % license_name)
	assert_true(text.ends_with("\n"))
