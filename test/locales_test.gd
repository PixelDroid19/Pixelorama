extends GdUnitTestSuite
## The translations load: every language translates the menus, and the strings added for drawing
## with a finger are translated in the languages that have them.

var previous_locale: String


func before_test() -> void:
	previous_locale = TranslationServer.get_locale()


func after_test() -> void:
	Global.set_locale(previous_locale)


func test_every_language_translates_the_menus() -> void:
	var untranslated := []
	for locale in Global.loaded_locales:
		Global.set_locale(locale, false)
		if not locale.begins_with("en") and tr("Scale Image") == "Scale Image":
			untranslated.append(locale)
	assert_array(untranslated).is_empty()


func test_touch_strings_are_translated() -> void:
	for locale in ["el_GR", "ja_JP", "ro_RO", "zh_CN"]:
		Global.set_locale(locale, false)
		for text in ["Touch", "Draw with finger"]:
			var message := "%s: %s" % [locale, text]
			assert_str(tr(text)).override_failure_message(message).is_not_equal(text)
