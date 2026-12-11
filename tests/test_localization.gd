extends SceneTree

const GameStateScript := preload("res://scripts/autoload/game_state.gd")

var _failures: int = 0
var _checks: int = 0


func _assert(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		push_error("[FAIL] " + msg)
		print("[FAIL] " + msg)


func _count_placeholders(text: String) -> Dictionary:
	return {
		"d": text.count("%d"),
		"s": text.count("%s"),
	}


func _initialize() -> void:
	print("=== LOCALIZATION UNIT TESTS ===")

	# 1. Device locale resolution rules
	_assert(GameStateScript.resolve_device_locale("vi") == "vi", "vi -> vi")
	_assert(GameStateScript.resolve_device_locale("vi_VN") == "vi", "vi_VN -> vi")
	_assert(GameStateScript.resolve_device_locale("vi-VN") == "vi", "vi-VN -> vi")
	_assert(GameStateScript.resolve_device_locale("VI_vn") == "vi", "VI_vn -> vi")
	_assert(GameStateScript.resolve_device_locale("en") == "en", "en -> en")
	_assert(GameStateScript.resolve_device_locale("en_US") == "en", "en_US -> en")
	_assert(GameStateScript.resolve_device_locale("en-GB") == "en", "en-GB -> en")
	_assert(GameStateScript.resolve_device_locale("ja_JP") == "en", "ja_JP fallback -> en")
	_assert(GameStateScript.resolve_device_locale("fr_FR") == "en", "fr_FR fallback -> en")
	_assert(GameStateScript.resolve_device_locale("ko_KR") == "en", "ko_KR fallback -> en")

	# 2. Verify imported translations exist and load cleanly
	var en_path := "res://assets/locales/translations.en.translation"
	var vi_path := "res://assets/locales/translations.vi.translation"
	_assert(ResourceLoader.exists(en_path), "EN translation resource exists")
	_assert(ResourceLoader.exists(vi_path), "VI translation resource exists")

	# Parse keys from CSV and validate every key in both locales
	var csv_file := FileAccess.open("res://assets/locales/translations.csv", FileAccess.READ)
	_assert(csv_file != null, "translations.csv readable")
	var keys: Array[String] = []
	if csv_file != null:
		var _header := csv_file.get_csv_line()
		while not csv_file.eof_reached():
			var row := csv_file.get_csv_line()
			if row.size() >= 3 and not row[0].strip_edges().is_empty():
				keys.append(row[0].strip_edges())
		csv_file.close()
	_assert(keys.size() >= 80, "Expected >= 80 translation keys, got %d" % keys.size())

	var prev_locale := TranslationServer.get_locale()

	for k in keys:
		TranslationServer.set_locale("en")
		var en_val := TranslationServer.translate(k)
		TranslationServer.set_locale("vi")
		var vi_val := TranslationServer.translate(k)
		_assert(en_val != k and not en_val.is_empty(), "EN translation present for key: " + k)
		_assert(vi_val != k and not vi_val.is_empty(), "VI translation present for key: " + k)
		_assert(en_val != vi_val, "EN and VI differ for key: " + k)
		var ph_en := _count_placeholders(en_val)
		var ph_vi := _count_placeholders(vi_val)
		_assert(ph_en["d"] == ph_vi["d"] and ph_en["s"] == ph_vi["s"], "Format placeholders match for key: " + k)

	# 3. Verify GameState planet metadata & chapter guides switch cleanly between EN and VI
	var gs := GameStateScript.new()
	TranslationServer.set_locale("en")
	var kim_en := gs.get_planet_meta("kim")
	_assert(str(kim_en["name"]) == "Metal Planet", "EN kim name == Metal Planet, got: " + str(kim_en["name"]))
	var td_en := gs.get_planet_meta("trai_dat")
	_assert(str(td_en["name"]) == "Planet Earth", "EN trai_dat name == Planet Earth, got: " + str(td_en["name"]))
	var g_en := gs.get_chapter_guide("hoa", GameStateScript.DIFFICULTY_HARD)
	_assert(str(g_en["title"]).contains("FIRE PLANET"), "EN Challenge Hoa guide title contains FIRE PLANET")
	_assert(str(g_en["body"]).contains("5×5"), "EN Challenge Hoa guide body contains 5x5")

	TranslationServer.set_locale("vi")
	var kim_vi := gs.get_planet_meta("kim")
	_assert(str(kim_vi["name"]) == "Hành tinh Kim", "VI kim name == Hành tinh Kim, got: " + str(kim_vi["name"]))
	var g_vi := gs.get_chapter_guide("hoa", GameStateScript.DIFFICULTY_HARD)
	_assert(str(g_vi["title"]).contains("HỎA"), "VI Challenge Hoa guide title contains HỎA")
	gs.free()

	# 4. Verify key map/UI titles in both locales (used by CurvedRibbonLabel & scenes)
	TranslationServer.set_locale("en")
	_assert(TranslationServer.translate("UI_MAP_TITLE") == "JOURNEY MAP", "EN map title == JOURNEY MAP")
	_assert(TranslationServer.translate("UI_MODE_NORMAL") == "NORMAL", "EN normal mode == NORMAL")
	_assert(TranslationServer.translate("UI_MODE_CHALLENGE") == "CHALLENGE", "EN challenge mode == CHALLENGE")
	TranslationServer.set_locale("vi")
	_assert(TranslationServer.translate("UI_MAP_TITLE") == "BẢN ĐỒ HÀNH TRÌNH", "VI map title == BẢN ĐỒ HÀNH TRÌNH")
	_assert(TranslationServer.translate("UI_MODE_NORMAL") == "THƯỜNG", "VI normal mode == THƯỜNG")
	_assert(TranslationServer.translate("UI_MODE_CHALLENGE") == "THỬ THÁCH", "VI challenge mode == THỬ THÁCH")

	TranslationServer.set_locale(prev_locale)
	print("PASSED %d/%d localization checks (failures=%d)" % [_checks - _failures, _checks, _failures])
	quit(0 if _failures == 0 else 1)
