extends TestCase


func test_license_text_contains_required_notices() -> bool:
	var text := LicensesScreen.build_text()
	assert_true(text.contains(Engine.get_license_text().strip_edges()), "Godot lisans metni var")
	assert_true(text.contains("SIL OPEN FONT LICENSE"), "yazı tipi lisans metni var")
	assert_true(text.contains("The Rubik Project Authors"), "yazı tipi telif satırı var")
	assert_true(text.contains("FreeType"), "motor bileşenleri listeleniyor")
	return true


func test_font_license_is_exported() -> bool:
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK, "dışa aktarma ayarı okunur")
	for section: String in ["preset.0", "preset.1"]:
		var filter: String = presets.get_value(section, "include_filter", "")
		assert_true(filter.contains("assets/fonts/OFL.txt"), "%s yazı tipi lisansını pakete alır" % section)
	return true


func test_pause_menu_reopens_without_license_window() -> bool:
	var menu := PauseMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menu)
	menu.open("")
	menu._licenses.open()
	assert_true(menu._licenses.visible, "lisanslar açılır")
	menu.open("")
	assert_false(menu._licenses.visible, "menü yeniden açılınca lisanslar kapalıdır")
	menu.free()
	return true
