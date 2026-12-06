extends GutTest


func test_translation_keys() -> void:
	assert_eq(MatchOutcome.to_translation_key(MatchOutcome.Value.VICTORY), "GAMEOVER_VICTORY")
	assert_eq(MatchOutcome.to_translation_key(MatchOutcome.Value.DEFEAT), "GAMEOVER_DEFEAT")
	assert_eq(MatchOutcome.to_translation_key(MatchOutcome.Value.SURRENDER), "GAMEOVER_SURRENDER")
	assert_eq(MatchOutcome.to_translation_key(MatchOutcome.Value.NONE), "")


func test_only_victory_is_a_win() -> void:
	assert_true(MatchOutcome.is_win(MatchOutcome.Value.VICTORY))
	assert_false(MatchOutcome.is_win(MatchOutcome.Value.DEFEAT))
	assert_false(MatchOutcome.is_win(MatchOutcome.Value.SURRENDER))


func test_every_outcome_key_is_translated() -> void:
	for outcome: MatchOutcome.Value in [MatchOutcome.Value.VICTORY, MatchOutcome.Value.DEFEAT, MatchOutcome.Value.SURRENDER]:
		var key: String = MatchOutcome.to_translation_key(outcome)
		for locale: String in SettingsData.SUPPORTED_LOCALES:
			var translation: Translation = TranslationServer.get_translation_object(locale)
			assert_not_null(translation, "translation for %s" % locale)
			if translation != null:
				assert_ne(String(translation.get_message(key)), "", "%s in %s" % [key, locale])
