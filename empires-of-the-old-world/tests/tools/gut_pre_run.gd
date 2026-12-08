extends GutHookScript
## Runs before the GUT suite (.gutconfig.json "pre_run_script"): match saves made
## by tests that start real matches (a mission start autosaves, F10) go to a
## test folder, never to the player's user://saves.

const TEST_SAVES: String = "user://test_saves"


func run() -> void:
	GameManager.saves = SaveService.new(TEST_SAVES)
