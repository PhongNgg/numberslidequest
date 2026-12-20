extends Node

signal ads_removed_changed(removed: bool)
signal surge_charges_changed(amount: int)

const SAVE_PATH := "user://koro_save.json"
const TEST_SAVE_PATH := "user://test_save.json"
var save_path: String = SAVE_PATH
const LOCALE_EN := "en"
const LOCALE_VI := "vi"
const DIFFICULTY_EASY := "easy"
const DIFFICULTY_HARD := "hard"
const LEVELS_PATHS: Dictionary = {
	"easy": "res://data/levels_easy.json",
	"hard": "res://data/levels_hard.json",
}

const PLANET_ORDER: Array[String] = ["kim", "moc", "thuy", "hoa", "tho", "trai_dat"]

# Playliner-scaled first-clear rewards by mode & difficulty tier (Challenge yields ~2x Normal)
const TIER_REWARDS: Dictionary = {
	"easy": {
		"hard": {"hints": 1, "surges": 0},
		"super_hard": {"hints": 2, "surges": 1},
		"ultra_hard": {"hints": 3, "surges": 2},
	},
	"hard": {
		"hard": {"hints": 2, "surges": 0},
		"super_hard": {"hints": 3, "surges": 2},
		"ultra_hard": {"hints": 5, "surges": 3},
	},
}

const CHAPTER_KEY_REWARDS: Dictionary = {
	"easy": {"hints": 2, "surges": 2, "auto_solves": 1},
	"hard": {"hints": 4, "surges": 4, "auto_solves": 2},
}

const DEFAULT_HINTS: int = 5
const DEFAULT_AUTO_SOLVES: int = 2
const ENERGY_EXCHANGE_HINTS_COST: int = 2
const ENERGY_EXCHANGE_HINTS_AMOUNT: int = 3
const ENERGY_EXCHANGE_AUTO_SOLVE_COST: int = 5
const ENERGY_EXCHANGE_AUTO_SOLVE_AMOUNT: int = 1
const MAX_STORED_PURCHASE_TOKENS: int = 50
const REMOVE_ADS_SOFT_OFFER_AFTER_INTERSTITIALS: int = 1
const REMOVE_ADS_SOFT_OFFER_COOLDOWN_SEC: int = 86400

const STAR_3_PAR_RATIO: float = 1.15
const STAR_2_PAR_RATIO: float = 1.60

const PLANET_META: Dictionary = {
	"kim": {
		"chapter": 1,
		"bg_texture": "res://assets/textures/01_backdrops/bg_planet_kim.webp",
		"planet_sprite": "res://assets/textures/03_planets/planet_kim.webp",
		"ribbon_texture": "res://assets/textures/03_chapter_ribbons/ribbon_ch1_kim.webp",
		"ribbon_safe_anchors": [0.13, 0.28, 0.87, 0.72],
		"ribbon_text_color": Color(0.847, 0.961, 1.0, 1.0),
		"ribbon_outline_color": Color(0.369, 0.263, 0.118, 1.0),
		"ribbon_outline_size": 8,
		"ribbon_arch_ratio": 0.14,
		"name": "PLANET_KIM_NAME",
		"subtitle": "PLANET_KIM_SUBTITLE",
		"mechanic_desc": "PLANET_KIM_MECHANIC",
		"guide_title": "GUIDE_KIM_TITLE",
		"guide_body": "GUIDE_KIM_BODY",
		"key_name": "PLANET_KIM_KEY",
		"frame_color": Color(0.78, 0.58, 0.22),
		"tray_color": Color(0.18, 0.14, 0.09),
		"frame_texture": "res://assets/textures/01_kim/frame_kim.webp",
		"frame_inner_ratio": 0.709,
		"tile_textures": [
			"res://assets/textures/01_kim/tile_kim_gold.webp",
			"res://assets/textures/01_kim/tile_kim_silver.webp",
			"res://assets/textures/01_kim/tile_kim_copper.webp",
		],
		"locked_texture": "res://assets/textures/01_kim/tile_kim_locked.webp",
		"number_color": Color(1.0, 0.98, 0.88),
		"number_outline": Color(0.16, 0.09, 0.02, 0.98),
		"tile_palette": [Color(0.88, 0.72, 0.32), Color(0.75, 0.78, 0.84), Color(0.76, 0.50, 0.30)],
		"accent": Color(1.0, 0.86, 0.38),
		"metallic": 0.55,
		"roughness": 0.28,
		"planet_color": Color(0.95, 0.76, 0.30),
	},
	"moc": {
		"chapter": 2,
		"bg_texture": "res://assets/textures/01_backdrops/bg_planet_moc.webp",
		"planet_sprite": "res://assets/textures/03_planets/planet_moc.webp",
		"ribbon_texture": "res://assets/textures/03_chapter_ribbons/ribbon_ch2_moc.webp",
		"ribbon_safe_anchors": [0.12, 0.30, 0.88, 0.78],
		"ribbon_text_color": Color(0.847, 0.961, 1.0, 1.0),
		"ribbon_outline_color": Color(0.369, 0.263, 0.118, 1.0),
		"ribbon_outline_size": 8,
		"ribbon_arch_ratio": 0.0,
		"name": "PLANET_MOC_NAME",
		"subtitle": "PLANET_MOC_SUBTITLE",
		"mechanic_desc": "PLANET_MOC_MECHANIC",
		"guide_title": "GUIDE_MOC_TITLE",
		"guide_body": "GUIDE_MOC_BODY",
		"key_name": "PLANET_MOC_KEY",
		"frame_color": Color(0.45, 0.29, 0.15),
		"tray_color": Color(0.16, 0.11, 0.06),
		"frame_texture": "res://assets/textures/02_moc/frame_moc.webp",
		"frame_inner_ratio": 0.610,
		"tile_textures": [
			"res://assets/textures/02_moc/tile_moc_emerald.webp",
			"res://assets/textures/02_moc/tile_moc_moss_jade.webp",
			"res://assets/textures/02_moc/tile_moc_wood.webp",
		],
		"obstacle_texture": "res://assets/textures/02_moc/tile_moc_stump_obstacle.webp",
		"number_color": Color(1.0, 0.96, 0.78),
		"number_outline": Color(0.12, 0.16, 0.05, 0.98),
		"tile_palette": [Color(0.32, 0.68, 0.42), Color(0.42, 0.76, 0.46), Color(0.55, 0.42, 0.24)],
		"accent": Color(0.48, 0.96, 0.52),
		"metallic": 0.08,
		"roughness": 0.52,
		"planet_color": Color(0.26, 0.78, 0.42),
	},
	"thuy": {
		"chapter": 3,
		"bg_texture": "res://assets/textures/01_backdrops/bg_planet_thuy.webp",
		"planet_sprite": "res://assets/textures/03_planets/planet_thuy.webp",
		"ribbon_texture": "res://assets/textures/03_chapter_ribbons/ribbon_ch3_thuy.webp",
		"ribbon_safe_anchors": [0.14, 0.24, 0.86, 0.76],
		"ribbon_text_color": Color(0.847, 0.961, 1.0, 1.0),
		"ribbon_outline_color": Color(0.24, 0.17, 0.07, 1.0),
		"ribbon_outline_size": 9,
		"ribbon_arch_ratio": 0.12,
		"name": "PLANET_THUY_NAME",
		"subtitle": "PLANET_THUY_SUBTITLE",
		"mechanic_desc": "PLANET_THUY_MECHANIC",
		"guide_title": "GUIDE_THUY_TITLE",
		"guide_body": "GUIDE_THUY_BODY",
		"key_name": "PLANET_THUY_KEY",
		"frame_color": Color(0.22, 0.68, 0.84),
		"tray_color": Color(0.07, 0.22, 0.34),
		"frame_texture": "res://assets/textures/03_thuy/frame_thuy.webp",
		"frame_inner_ratio": 0.693,
		"tile_textures": [
			"res://assets/textures/03_thuy/tile_thuy_sky_ice.webp",
			"res://assets/textures/03_thuy/tile_thuy_seafoam.webp",
			"res://assets/textures/03_thuy/tile_thuy_pearl.webp",
			"res://assets/textures/03_thuy/tile_thuy_ripple_crystal.webp",
		],
		"number_color": Color(1.0, 1.0, 1.0),
		"number_outline": Color(0.05, 0.16, 0.28, 0.98),
		"tile_palette": [Color(0.28, 0.72, 0.92), Color(0.45, 0.86, 0.82), Color(0.88, 0.95, 0.98)],
		"accent": Color(0.45, 0.95, 1.0),
		"metallic": 0.18,
		"roughness": 0.18,
		"planet_color": Color(0.25, 0.76, 0.96),
	},
	"hoa": {
		"chapter": 4,
		"bg_texture": "res://assets/textures/01_backdrops/bg_planet_hoa.webp",
		"planet_sprite": "res://assets/textures/03_planets/planet_hoa.webp",
		"ribbon_texture": "res://assets/textures/03_chapter_ribbons/ribbon_ch4_hoa.webp",
		"ribbon_safe_anchors": [0.12, 0.26, 0.88, 0.74],
		"ribbon_text_color": Color(1.0, 0.902, 0.60, 1.0),
		"ribbon_outline_color": Color(0.369, 0.263, 0.118, 1.0),
		"ribbon_outline_size": 8,
		"ribbon_arch_ratio": 0.0,
		"name": "PLANET_HOA_NAME",
		"subtitle": "PLANET_HOA_SUBTITLE",
		"mechanic_desc": "PLANET_HOA_MECHANIC",
		"guide_title": "GUIDE_HOA_TITLE",
		"guide_body": "GUIDE_HOA_BODY",
		"key_name": "PLANET_HOA_KEY",
		"frame_color": Color(0.26, 0.22, 0.24),
		"tray_color": Color(0.18, 0.06, 0.04),
		"frame_texture": "res://assets/textures/04_hoa/frame_hoa.webp",
		"frame_inner_ratio": 0.638,
		"tile_textures": [
			"res://assets/textures/04_hoa/tile_hoa_basalt.webp",
			"res://assets/textures/04_hoa/tile_hoa_amber_rock.webp",
			"res://assets/textures/04_hoa/tile_hoa_obsidian_magma.webp",
			"res://assets/textures/04_hoa/tile_hoa_lava_core.webp",
		],
		"number_color": Color(1.0, 0.82, 0.36),
		"number_outline": Color(0.18, 0.04, 0.02, 0.98),
		"tile_palette": [Color(0.30, 0.26, 0.28), Color(0.40, 0.26, 0.22), Color(0.54, 0.24, 0.14)],
		"accent": Color(1.0, 0.52, 0.16),
		"metallic": 0.22,
		"roughness": 0.42,
		"planet_color": Color(0.98, 0.38, 0.14),
	},
	"tho": {
		"chapter": 5,
		"bg_texture": "res://assets/textures/01_backdrops/bg_planet_tho.webp",
		"planet_sprite": "res://assets/textures/03_planets/planet_tho.webp",
		"ribbon_texture": "res://assets/textures/03_chapter_ribbons/ribbon_ch5_tho.webp",
		"ribbon_safe_anchors": [0.13, 0.28, 0.87, 0.80],
		"ribbon_text_color": Color(1.0, 0.96, 0.86, 1.0),
		"ribbon_outline_color": Color(0.29, 0.18, 0.06, 1.0),
		"ribbon_outline_size": 9,
		"ribbon_arch_ratio": 0.0,
		"name": "PLANET_THO_NAME",
		"subtitle": "PLANET_THO_SUBTITLE",
		"mechanic_desc": "PLANET_THO_MECHANIC",
		"guide_title": "GUIDE_THO_TITLE",
		"guide_body": "GUIDE_THO_BODY",
		"key_name": "PLANET_THO_KEY",
		"frame_color": Color(0.68, 0.50, 0.28),
		"tray_color": Color(0.22, 0.15, 0.09),
		"frame_texture": "res://assets/textures/05_tho/frame_tho.webp",
		"frame_inner_ratio": 0.837,
		"tile_textures": [
			"res://assets/textures/05_tho/tile_tho_sandstone.webp",
			"res://assets/textures/05_tho/tile_tho_terracotta.webp",
			"res://assets/textures/05_tho/tile_tho_limestone.webp",
		],
		"heavy_texture": "res://assets/textures/05_tho/tile_tho_heavy_rune.webp",
		"number_color": Color(1.0, 0.97, 0.86),
		"number_outline": Color(0.20, 0.10, 0.04, 0.98),
		"tile_palette": [Color(0.84, 0.68, 0.42), Color(0.76, 0.48, 0.32), Color(0.88, 0.80, 0.64)],
		"accent": Color(1.0, 0.80, 0.40),
		"metallic": 0.06,
		"roughness": 0.65,
		"planet_color": Color(0.86, 0.62, 0.34),
	},
	"trai_dat": {
		"chapter": 6,
		"bg_texture": "res://assets/textures/01_backdrops/bg_planet_trai_dat.webp",
		"planet_sprite": "res://assets/textures/03_planets/planet_trai_dat.webp",
		"ribbon_texture": "res://assets/textures/03_chapter_ribbons/ribbon_ch6_trai_dat.webp",
		"ribbon_safe_anchors": [0.14, 0.36, 0.86, 0.82],
		"ribbon_text_color": Color(0.847, 0.961, 1.0, 1.0),
		"ribbon_outline_color": Color(0.369, 0.263, 0.118, 1.0),
		"ribbon_outline_size": 8,
		"ribbon_arch_ratio": 0.0,
		"name": "PLANET_TRAI_DAT_NAME",
		"subtitle": "PLANET_TRAI_DAT_SUBTITLE",
		"mechanic_desc": "PLANET_TRAI_DAT_MECHANIC",
		"guide_title": "GUIDE_TRAI_DAT_TITLE",
		"guide_body": "GUIDE_TRAI_DAT_BODY",
		"key_name": "PLANET_TRAI_DAT_KEY",
		"frame_color": Color(0.90, 0.88, 0.84),
		"tray_color": Color(0.24, 0.26, 0.30),
		"frame_texture": "res://assets/textures/06_trai_dat/frame_trai_dat.webp",
		"frame_inner_ratio": 0.756,
		"tile_textures": [
			"res://assets/textures/06_trai_dat/tile_trai_dat_cream_ceramic.webp",
			"res://assets/textures/06_trai_dat/tile_trai_dat_sky_ceramic.webp",
			"res://assets/textures/06_trai_dat/tile_trai_dat_gold_ceramic.webp",
			"res://assets/textures/06_trai_dat/tile_trai_dat_harmony_leaf.webp",
		],
		"locked_texture": "res://assets/textures/01_kim/tile_kim_locked.webp",
		"obstacle_texture": "res://assets/textures/02_moc/tile_moc_stump_obstacle.webp",
		"heavy_texture": "res://assets/textures/05_tho/tile_tho_heavy_rune.webp",
		"number_color": Color(1.0, 0.98, 0.92),
		"number_outline": Color(0.14, 0.12, 0.08, 0.98),
		"tile_palette": [Color(0.96, 0.92, 0.80), Color(0.36, 0.72, 0.92), Color(0.92, 0.74, 0.34)],
		"accent": Color(0.42, 0.98, 0.62),
		"metallic": 0.14,
		"roughness": 0.28,
		"planet_color": Color(0.24, 0.72, 0.56),
	},
}

var levels_db: Dictionary = {}
var _levels_db_by_mode: Dictionary = {}
var _levels_loaded_mode: String = ""
var _planet_meta_cache: Dictionary = {}
var _planet_meta_cache_locale: String = ""
var current_difficulty: String = DIFFICULTY_EASY
var current_planet_id: String = "kim"
var current_level_num: int = 1

var progress: Dictionary = {}
var session_interstitials_shown: int = 0


static func _make_default_mode_progress() -> Dictionary:
	return {
		"unlocked_planet_index": 0,
		"keys_collected": [],
		"completed_levels": {},
		"level_stats": {},
		"life_restored": false,
		"surge_charges": 0,
		"hints_remaining": DEFAULT_HINTS,
		"auto_solves_remaining": DEFAULT_AUTO_SOLVES,
		"highest_level": {
			"kim": 1, "moc": 1, "thuy": 1, "hoa": 1, "tho": 1, "trai_dat": 1
		},
	}


func _init_default_progress() -> void:
	progress = {
		"difficulty": DIFFICULTY_EASY,
		"seen_intro": false,
		"seen_guides": [],
		"remove_ads": false,
		"purchased_auto_solves": 0,
		"consumed_purchase_tokens": [],
		"last_remove_ads_offer_unix": 0,
		"easy": _make_default_mode_progress(),
		"hard": _make_default_mode_progress(),
	}


func _ready() -> void:
	apply_system_locale()
	for arg in OS.get_cmdline_user_args():
		if arg == "--test-save":
			save_path = TEST_SAVE_PATH
	_init_default_progress()
	load_save()
	current_difficulty = str(progress.get("difficulty", DIFFICULTY_EASY))
	if current_difficulty != DIFFICULTY_EASY and current_difficulty != DIFFICULTY_HARD:
		current_difficulty = DIFFICULTY_EASY
	# Defer JSON level parsing until first requested (avoids cold-start stall before first frame)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		apply_system_locale()


static func resolve_device_locale(raw_locale: String = "") -> String:
	var source := raw_locale
	if source.is_empty():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--locale="):
				source = arg.substr("--locale=".length())
				break
	if source.is_empty():
		source = OS.get_locale()
	var normalized := source.strip_edges().to_lower()
	if normalized == LOCALE_VI or normalized.begins_with("vi_") or normalized.begins_with("vi-"):
		return LOCALE_VI
	return LOCALE_EN


func apply_system_locale() -> String:
	var target_locale := resolve_device_locale()
	if TranslationServer.get_locale() != target_locale:
		TranslationServer.set_locale(target_locale)
	return target_locale


func _ensure_levels_loaded() -> void:
	if _levels_loaded_mode == current_difficulty and not levels_db.is_empty():
		return
	if _levels_db_by_mode.has(current_difficulty):
		var cached: Dictionary = _levels_db_by_mode[current_difficulty]
		if not cached.is_empty():
			levels_db = cached
			_levels_loaded_mode = current_difficulty
			return
	_load_levels_db(current_difficulty)


func _load_levels_db(mode: String) -> void:
	var path: String = str(LEVELS_PATHS.get(mode, LEVELS_PATHS[DIFFICULTY_EASY]))
	if not FileAccess.file_exists(path):
		push_error("Missing levels database: " + path)
		levels_db = {}
		_levels_loaded_mode = ""
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		_levels_db_by_mode[mode] = parsed
		levels_db = parsed
		_levels_loaded_mode = mode
	else:
		levels_db = {}
		_levels_loaded_mode = ""


func get_difficulty() -> String:
	return current_difficulty


func set_difficulty(mode: String) -> void:
	var target := DIFFICULTY_HARD if mode == DIFFICULTY_HARD else DIFFICULTY_EASY
	if target == current_difficulty and _levels_loaded_mode == target and not levels_db.is_empty():
		return
	current_difficulty = target
	progress["difficulty"] = target
	if not progress.has(target) or typeof(progress[target]) != TYPE_DICTIONARY:
		progress[target] = _make_default_mode_progress()
	if _levels_db_by_mode.has(target):
		levels_db = _levels_db_by_mode[target]
		_levels_loaded_mode = target
	else:
		_levels_loaded_mode = ""
		levels_db = {}
	save_game()


func get_mode_progress(mode: String = "") -> Dictionary:
	var key := current_difficulty if mode.is_empty() else mode
	if not progress.has(key) or typeof(progress[key]) != TYPE_DICTIONARY:
		progress[key] = _make_default_mode_progress()
	return progress[key]


func set_save_path(path: String) -> void:
	if path.is_empty():
		return
	save_path = path


func load_save() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var raw_text := FileAccess.get_file_as_string(save_path)
	var json := JSON.new()
	if json.parse(raw_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	var parsed: Dictionary = json.data

	# Migrate legacy flat save format into "easy" bucket if needed
	if not parsed.has("easy") and (parsed.has("highest_level") or parsed.has("keys_collected")):
		var migrated := _make_default_mode_progress()
		migrated["unlocked_planet_index"] = int(parsed.get("unlocked_planet_index", 0))
		migrated["keys_collected"] = parsed.get("keys_collected", [])
		migrated["life_restored"] = bool(parsed.get("life_restored", false))
		if typeof(parsed.get("highest_level", null)) == TYPE_DICTIONARY:
			migrated["highest_level"] = parsed["highest_level"]
		if typeof(parsed.get("stars", null)) == TYPE_DICTIONARY:
			var comp: Dictionary = {}
			for sk in parsed["stars"].keys():
				if int(parsed["stars"][sk]) > 0:
					comp[sk] = true
			migrated["completed_levels"] = comp
		migrated["surge_charges"] = maxi(0, int(parsed.get("surge_charges", 0)))
		migrated["hints_remaining"] = maxi(0, int(parsed.get("hints_remaining", DEFAULT_HINTS)))
		migrated["auto_solves_remaining"] = maxi(0, int(parsed.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES)))
		progress["easy"] = migrated
		progress["hard"] = _make_default_mode_progress()
		progress["seen_intro"] = bool(parsed.get("seen_intro", false))
		progress["seen_guides"] = parsed.get("seen_guides", [])
		progress["difficulty"] = DIFFICULTY_EASY
		return

	for k in parsed.keys():
		progress[k] = parsed[k]
	if not progress.has("easy") or typeof(progress["easy"]) != TYPE_DICTIONARY:
		progress["easy"] = _make_default_mode_progress()
	if not progress.has("hard") or typeof(progress["hard"]) != TYPE_DICTIONARY:
		progress["hard"] = _make_default_mode_progress()

	# Migrate legacy shared top-level resources (surge_charges, hints_remaining, auto_solves_remaining) into per-mode buckets once
	var easy_mp: Dictionary = progress["easy"]
	var hard_mp: Dictionary = progress["hard"]
	var saved_mode := str(progress.get("difficulty", DIFFICULTY_EASY))
	if saved_mode != DIFFICULTY_HARD:
		saved_mode = DIFFICULTY_EASY

	if not easy_mp.has("surge_charges") and not hard_mp.has("surge_charges"):
		var legacy_surges := maxi(0, int(progress.get("surge_charges", 0)))
		easy_mp["surge_charges"] = legacy_surges if saved_mode == DIFFICULTY_EASY else 0
		hard_mp["surge_charges"] = legacy_surges if saved_mode == DIFFICULTY_HARD else 0
	else:
		if not easy_mp.has("surge_charges"):
			easy_mp["surge_charges"] = 0
		if not hard_mp.has("surge_charges"):
			hard_mp["surge_charges"] = 0
	progress.erase("surge_charges")

	if not easy_mp.has("hints_remaining") and not hard_mp.has("hints_remaining"):
		var legacy_hints := maxi(0, int(progress.get("hints_remaining", DEFAULT_HINTS)))
		easy_mp["hints_remaining"] = legacy_hints if saved_mode == DIFFICULTY_EASY else DEFAULT_HINTS
		hard_mp["hints_remaining"] = legacy_hints if saved_mode == DIFFICULTY_HARD else DEFAULT_HINTS
	else:
		if not easy_mp.has("hints_remaining"):
			easy_mp["hints_remaining"] = DEFAULT_HINTS
		if not hard_mp.has("hints_remaining"):
			hard_mp["hints_remaining"] = DEFAULT_HINTS
	progress.erase("hints_remaining")

	if not easy_mp.has("auto_solves_remaining") and not hard_mp.has("auto_solves_remaining"):
		var legacy_autos := maxi(0, int(progress.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES)))
		easy_mp["auto_solves_remaining"] = legacy_autos if saved_mode == DIFFICULTY_EASY else DEFAULT_AUTO_SOLVES
		hard_mp["auto_solves_remaining"] = legacy_autos if saved_mode == DIFFICULTY_HARD else DEFAULT_AUTO_SOLVES
	else:
		if not easy_mp.has("auto_solves_remaining"):
			easy_mp["auto_solves_remaining"] = DEFAULT_AUTO_SOLVES
		if not hard_mp.has("auto_solves_remaining"):
			hard_mp["auto_solves_remaining"] = DEFAULT_AUTO_SOLVES
	easy_mp["auto_solves_remaining"] = maxi(0, int(easy_mp.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES)))
	hard_mp["auto_solves_remaining"] = maxi(0, int(hard_mp.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES)))
	progress.erase("auto_solves_remaining")
	progress["purchased_auto_solves"] = maxi(0, int(progress.get("purchased_auto_solves", 0)))
	if typeof(progress.get("consumed_purchase_tokens", null)) != TYPE_ARRAY:
		progress["consumed_purchase_tokens"] = []
	progress["last_remove_ads_offer_unix"] = maxi(0, int(progress.get("last_remove_ads_offer_unix", 0)))


func save_game() -> void:
	var serialized := JSON.stringify(progress, "\t")
	var tmp_path := save_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		f = FileAccess.open(save_path, FileAccess.WRITE)
		if f:
			f.store_string(serialized)
			f.close()
		return
	f.store_string(serialized)
	f.flush()
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(save_path)
	var err := DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(abs_dst)
			err = DirAccess.rename_absolute(abs_tmp, abs_dst)
		if err != OK:
			var df := FileAccess.open(save_path, FileAccess.WRITE)
			if df:
				df.store_string(serialized)
				df.close()
			DirAccess.remove_absolute(abs_tmp)


func reset_current_mode_progress(mode: String = "") -> void:
	var m := current_difficulty if mode.is_empty() else mode
	if m != DIFFICULTY_HARD:
		m = DIFFICULTY_EASY
	progress[m] = _make_default_mode_progress()
	if m == current_difficulty:
		current_planet_id = "kim"
		current_level_num = 1
	save_game()


func get_planet_meta(planet_id: String) -> Dictionary:
	var locale := TranslationServer.get_locale()
	if locale != _planet_meta_cache_locale:
		_planet_meta_cache.clear()
		_planet_meta_cache_locale = locale
	var key := planet_id if PLANET_META.has(planet_id) else "kim"
	if _planet_meta_cache.has(key):
		return _planet_meta_cache[key]
	var base: Dictionary = PLANET_META[key]
	var localized: Dictionary = base.duplicate()
	for field in ["name", "subtitle", "mechanic_desc", "guide_title", "guide_body", "key_name"]:
		if localized.has(field):
			localized[field] = tr(str(localized[field]))
	_planet_meta_cache[key] = localized
	return localized


func get_planet_levels(planet_id: String) -> Array:
	_ensure_levels_loaded()
	if levels_db.has("planets") and levels_db["planets"].has(planet_id):
		return levels_db["planets"][planet_id]["levels"]
	return []


func get_level_data(planet_id: String, level_num: int) -> Dictionary:
	var lvls := get_planet_levels(planet_id)
	var idx := clampi(level_num - 1, 0, max(0, lvls.size() - 1))
	if lvls.size() > 0:
		return lvls[idx]
	return {"level": 1, "size": 3, "board": [1,2,3,4,5,6,7,0,8], "par_moves": 1, "is_boss": false, "modifiers": {}, "solution_path": [[2, 2]]}


func get_total_levels(planet_id: String) -> int:
	return max(1, get_planet_levels(planet_id).size())


func get_unlocked_planet_index() -> int:
	return int(get_mode_progress().get("unlocked_planet_index", 0))


func get_keys_collected() -> Array:
	return get_mode_progress().get("keys_collected", [])


func is_life_restored() -> bool:
	return bool(get_mode_progress().get("life_restored", false))


func get_highest_level(planet_id: String) -> int:
	var hl: Dictionary = get_mode_progress().get("highest_level", {})
	return clampi(int(hl.get(planet_id, 1)), 1, get_total_levels(planet_id))


func get_planet_key_energy_ratio(planet_id: String) -> float:
	# Returns 0.0..1.0 energy fill toward the planet's Key (without exposing level numbers)
	var total := get_total_levels(planet_id)
	var mp := get_mode_progress()
	if mp.get("keys_collected", []).has(planet_id):
		return 1.0
	var completed := 0
	var comp_dict: Dictionary = mp.get("completed_levels", {})
	for lv in range(1, total + 1):
		if bool(comp_dict.get("%s_%d" % [planet_id, lv], false)):
			completed += 1
	return clampf(float(completed) / float(total), 0.0, 1.0)


func is_planet_unlocked(planet_id: String) -> bool:
	var idx := PLANET_ORDER.find(planet_id)
	return idx >= 0 and idx <= get_unlocked_planet_index()


func get_hints_remaining(mode: String = "") -> int:
	var mp := get_mode_progress(mode)
	return maxi(0, int(mp.get("hints_remaining", DEFAULT_HINTS)))


func consume_hint(mode: String = "") -> bool:
	var mp := get_mode_progress(mode)
	var cur := maxi(0, int(mp.get("hints_remaining", DEFAULT_HINTS)))
	if cur <= 0:
		return false
	mp["hints_remaining"] = cur - 1
	save_game()
	return true


func add_hints(amount: int, mode: String = "") -> void:
	var mp := get_mode_progress(mode)
	mp["hints_remaining"] = maxi(0, int(mp.get("hints_remaining", DEFAULT_HINTS))) + maxi(0, amount)
	save_game()


func get_purchased_auto_solves() -> int:
	return maxi(0, int(progress.get("purchased_auto_solves", 0)))


func get_auto_solves_remaining(mode: String = "") -> int:
	var mp := get_mode_progress(mode)
	return maxi(0, int(mp.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES))) + get_purchased_auto_solves()


func consume_auto_solve(mode: String = "") -> bool:
	var mp := get_mode_progress(mode)
	var free_cur := maxi(0, int(mp.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES)))
	if free_cur > 0:
		mp["auto_solves_remaining"] = free_cur - 1
		save_game()
		return true
	var purchased_cur := get_purchased_auto_solves()
	if purchased_cur > 0:
		progress["purchased_auto_solves"] = purchased_cur - 1
		save_game()
		return true
	return false


func add_auto_solves(amount: int, mode: String = "") -> void:
	var mp := get_mode_progress(mode)
	mp["auto_solves_remaining"] = maxi(0, int(mp.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES))) + maxi(0, amount)
	save_game()


func grant_auto_solves_for_token(amount: int, token: String, _mode: String = "") -> bool:
	if not token.is_empty() and has_granted_purchase_token(token):
		return false
	progress["purchased_auto_solves"] = get_purchased_auto_solves() + maxi(0, amount)
	if not token.is_empty():
		var tokens: Array = []
		var existing: Variant = progress.get("consumed_purchase_tokens", [])
		if existing is Array:
			tokens = (existing as Array).duplicate()
		if not tokens.has(token):
			tokens.append(token)
			while tokens.size() > MAX_STORED_PURCHASE_TOKENS:
				tokens.pop_front()
			progress["consumed_purchase_tokens"] = tokens
	save_game()
	return true


func is_ads_removed() -> bool:
	return bool(progress.get("remove_ads", false))


func set_ads_removed(removed: bool, save_immediately: bool = true) -> void:
	if is_ads_removed() == removed:
		return
	progress["remove_ads"] = removed
	if save_immediately:
		save_game()
	ads_removed_changed.emit(removed)


func record_interstitial_shown() -> int:
	session_interstitials_shown += 1
	return session_interstitials_shown


func can_show_remove_ads_soft_offer(now_unix: int = -1) -> bool:
	if is_ads_removed():
		return false
	if session_interstitials_shown < REMOVE_ADS_SOFT_OFFER_AFTER_INTERSTITIALS:
		return false
	var now := int(Time.get_unix_time_from_system()) if now_unix < 0 else now_unix
	var last_shown := int(progress.get("last_remove_ads_offer_unix", 0))
	return (now - last_shown) >= REMOVE_ADS_SOFT_OFFER_COOLDOWN_SEC


func mark_remove_ads_soft_offer_shown(now_unix: int = -1) -> void:
	var now := int(Time.get_unix_time_from_system()) if now_unix < 0 else now_unix
	progress["last_remove_ads_offer_unix"] = maxi(0, now)
	save_game()


func reset_remove_ads_soft_offer_state() -> void:
	session_interstitials_shown = 0
	progress["last_remove_ads_offer_unix"] = 0
	save_game()


func has_granted_purchase_token(token: String) -> bool:
	if token.is_empty():
		return false
	var tokens: Variant = progress.get("consumed_purchase_tokens", [])
	if tokens is Array:
		return (tokens as Array).has(token)
	return false


func mark_purchase_token_granted(token: String, save_immediately: bool = true) -> void:
	if token.is_empty():
		return
	var tokens: Array = []
	var existing: Variant = progress.get("consumed_purchase_tokens", [])
	if existing is Array:
		tokens = (existing as Array).duplicate()
	if tokens.has(token):
		return
	tokens.append(token)
	while tokens.size() > MAX_STORED_PURCHASE_TOKENS:
		tokens.pop_front()
	progress["consumed_purchase_tokens"] = tokens
	if save_immediately:
		save_game()


func add_surge_charges(amount: int, mode: String = "") -> void:
	var mp := get_mode_progress(mode)
	mp["surge_charges"] = maxi(0, int(mp.get("surge_charges", 0))) + maxi(0, amount)
	save_game()
	surge_charges_changed.emit(get_surge_charges(mode))


static func compute_star_rating(moves: int, par_moves: int) -> int:
	if moves <= 0 or par_moves <= 0:
		return 3
	if moves <= int(ceil(float(par_moves) * STAR_3_PAR_RATIO)):
		return 3
	if moves <= int(ceil(float(par_moves) * STAR_2_PAR_RATIO)):
		return 2
	return 1


static func get_tier_reward(tier: String, mode: String = DIFFICULTY_EASY) -> Dictionary:
	var bucket: Dictionary = TIER_REWARDS.get(mode, TIER_REWARDS[DIFFICULTY_EASY])
	var raw: Dictionary = bucket.get(tier, {})
	return {
		"hints": int(raw.get("hints", 0)),
		"surges": int(raw.get("surges", 0)),
	}


func get_level_stats(planet_id: String, level_num: int, mode: String = "") -> Dictionary:
	var mp := get_mode_progress(mode)
	var stats_map: Dictionary = mp.get("level_stats", {})
	var key := "%s_%d" % [planet_id, level_num]
	var raw: Dictionary = stats_map.get(key, {})
	return {
		"attempts": int(raw.get("attempts", 0)),
		"best_moves": int(raw.get("best_moves", 0)),
		"stars": int(raw.get("stars", 0)),
		"clears": int(raw.get("clears", 0)),
	}


func record_level_attempt(planet_id: String, level_num: int, persist: bool = false) -> int:
	var mp := get_mode_progress()
	var stats_map: Dictionary = mp.get("level_stats", {})
	var key := "%s_%d" % [planet_id, level_num]
	var entry: Dictionary = stats_map.get(key, {
		"attempts": 0,
		"best_moves": 0,
		"stars": 0,
		"clears": 0,
	})
	var next_attempts := int(entry.get("attempts", 0)) + 1
	entry["attempts"] = next_attempts
	stats_map[key] = entry
	mp["level_stats"] = stats_map
	if persist:
		save_game()
	return next_attempts


func has_seen_guide(planet_id: String) -> bool:
	return progress.get("seen_guides", []).has(planet_id)


func mark_guide_seen(planet_id: String) -> void:
	var seen: Array = progress.get("seen_guides", [])
	if not seen.has(planet_id):
		seen.append(planet_id)
		progress["seen_guides"] = seen
		save_game()


func complete_level(planet_id: String, level_num: int, moves: int = 0) -> Dictionary:
	var mp := get_mode_progress()
	var key := "%s_%d" % [planet_id, level_num]
	var comp_dict: Dictionary = mp.get("completed_levels", {})
	var first_clear := not bool(comp_dict.get(key, false))
	comp_dict[key] = true
	mp["completed_levels"] = comp_dict

	var lvl_data := get_level_data(planet_id, level_num)
	var tier := str(lvl_data.get("tier", "normal"))
	var par_moves := int(lvl_data.get("par_moves", 20))
	var stars := compute_star_rating(moves, par_moves)

	var stats_map: Dictionary = mp.get("level_stats", {})
	var entry: Dictionary = stats_map.get(key, {
		"attempts": 1,
		"best_moves": 0,
		"stars": 0,
		"clears": 0,
	})
	var prev_best := int(entry.get("best_moves", 0))
	var best_moves := prev_best
	if moves > 0 and (prev_best <= 0 or moves < prev_best):
		best_moves = moves
	entry["attempts"] = maxi(1, int(entry.get("attempts", 1)))
	entry["best_moves"] = best_moves
	entry["stars"] = maxi(int(entry.get("stars", 0)), stars)
	entry["clears"] = int(entry.get("clears", 0)) + 1
	stats_map[key] = entry
	mp["level_stats"] = stats_map

	var reward_hints := 0
	var reward_surges := 0
	var reward_auto_solves := 0
	if first_clear:
		var tier_rew := get_tier_reward(tier, current_difficulty)
		reward_hints += int(tier_rew["hints"])
		reward_surges += int(tier_rew["surges"])

	var total := get_total_levels(planet_id)
	var hl: Dictionary = mp.get("highest_level", {})
	var cur_high := int(hl.get(planet_id, 1))
	if level_num >= cur_high and level_num < total:
		hl[planet_id] = level_num + 1
	mp["highest_level"] = hl

	var awarded_key := false
	var triggered_ending := false

	if level_num >= total:
		var keys: Array = mp.get("keys_collected", [])
		if not keys.has(planet_id):
			keys.append(planet_id)
			mp["keys_collected"] = keys
			awarded_key = true
			var key_rew: Dictionary = CHAPTER_KEY_REWARDS.get(current_difficulty, CHAPTER_KEY_REWARDS[DIFFICULTY_EASY])
			reward_hints += int(key_rew.get("hints", 2))
			reward_surges += int(key_rew.get("surges", 2))
			reward_auto_solves += int(key_rew.get("auto_solves", 1))

		var p_idx := PLANET_ORDER.find(planet_id)
		if p_idx >= 0 and p_idx + 1 < PLANET_ORDER.size():
			mp["unlocked_planet_index"] = max(int(mp.get("unlocked_planet_index", 0)), p_idx + 1)
		elif planet_id == "trai_dat":
			mp["life_restored"] = true
			triggered_ending = true
			# Final level of the mode: all stages are cleared, so no bonus consumables are granted
			reward_hints = 0
			reward_surges = 0
			reward_auto_solves = 0

	if reward_hints > 0:
		mp["hints_remaining"] = get_hints_remaining() + reward_hints
	if reward_surges > 0:
		mp["surge_charges"] = get_surge_charges() + reward_surges
	if reward_auto_solves > 0:
		mp["auto_solves_remaining"] = maxi(0, int(mp.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES))) + reward_auto_solves

	save_game()
	if reward_surges > 0:
		surge_charges_changed.emit(get_surge_charges())
	return {
		"awarded_key": awarded_key,
		"triggered_ending": triggered_ending,
		"is_planet_finished": (level_num >= total),
		"first_clear": first_clear,
		"tier": tier,
		"stars": stars,
		"best_moves": best_moves,
		"attempts": int(entry["attempts"]),
		"reward_hints": reward_hints,
		"reward_surges": reward_surges,
		"reward_auto_solves": reward_auto_solves,
	}


const CHALLENGE_CHAPTER_GUIDES: Dictionary = {
	"kim": {"title": "GUIDE_HARD_KIM_TITLE", "body": "GUIDE_HARD_KIM_BODY"},
	"moc": {"title": "GUIDE_HARD_MOC_TITLE", "body": "GUIDE_HARD_MOC_BODY"},
	"thuy": {"title": "GUIDE_HARD_THUY_TITLE", "body": "GUIDE_HARD_THUY_BODY"},
	"hoa": {"title": "GUIDE_HARD_HOA_TITLE", "body": "GUIDE_HARD_HOA_BODY"},
	"tho": {"title": "GUIDE_HARD_THO_TITLE", "body": "GUIDE_HARD_THO_BODY"},
	"trai_dat": {"title": "GUIDE_HARD_TRAI_DAT_TITLE", "body": "GUIDE_HARD_TRAI_DAT_BODY"},
}


func get_chapter_guide(planet_id: String, difficulty: String = "") -> Dictionary:
	var mode := current_difficulty if difficulty.is_empty() else difficulty
	if mode == DIFFICULTY_HARD and CHALLENGE_CHAPTER_GUIDES.has(planet_id):
		var hard_cfg: Dictionary = CHALLENGE_CHAPTER_GUIDES[planet_id]
		return {
			"title": tr(str(hard_cfg.get("title", "GUIDE_DEFAULT_TITLE"))),
			"body": tr(str(hard_cfg.get("body", ""))),
		}
	var meta := get_planet_meta(planet_id)
	return {
		"title": str(meta.get("guide_title", tr("GUIDE_DEFAULT_TITLE"))),
		"body": str(meta.get("guide_body", "")),
	}


func get_surge_charges(mode: String = "") -> int:
	return maxi(0, int(get_mode_progress(mode).get("surge_charges", 0)))


func consume_surge_charge(amount: int = 1, mode: String = "") -> bool:
	var cost := maxi(1, amount)
	var mp := get_mode_progress(mode)
	var c := maxi(0, int(mp.get("surge_charges", 0)))
	if c < cost:
		return false
	mp["surge_charges"] = c - cost
	save_game()
	surge_charges_changed.emit(get_surge_charges(mode))
	return true


func exchange_energy_for_hints(mode: String = "") -> bool:
	var mp := get_mode_progress(mode)
	var cur_surges := maxi(0, int(mp.get("surge_charges", 0)))
	if cur_surges < ENERGY_EXCHANGE_HINTS_COST:
		return false
	mp["surge_charges"] = cur_surges - ENERGY_EXCHANGE_HINTS_COST
	mp["hints_remaining"] = maxi(0, int(mp.get("hints_remaining", DEFAULT_HINTS))) + ENERGY_EXCHANGE_HINTS_AMOUNT
	save_game()
	surge_charges_changed.emit(get_surge_charges(mode))
	return true


func exchange_energy_for_auto_solve(mode: String = "") -> bool:
	var mp := get_mode_progress(mode)
	var cur_surges := maxi(0, int(mp.get("surge_charges", 0)))
	if cur_surges < ENERGY_EXCHANGE_AUTO_SOLVE_COST:
		return false
	mp["surge_charges"] = cur_surges - ENERGY_EXCHANGE_AUTO_SOLVE_COST
	mp["auto_solves_remaining"] = maxi(0, int(mp.get("auto_solves_remaining", DEFAULT_AUTO_SOLVES))) + ENERGY_EXCHANGE_AUTO_SOLVE_AMOUNT
	save_game()
	surge_charges_changed.emit(get_surge_charges(mode))
	return true
