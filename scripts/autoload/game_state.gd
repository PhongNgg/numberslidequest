extends Node

const SAVE_PATH := "user://koro_save.json"
const DIFFICULTY_EASY := "easy"
const DIFFICULTY_HARD := "hard"
const LEVELS_PATHS: Dictionary = {
	"easy": "res://data/levels_easy.json",
	"hard": "res://data/levels_hard.json",
}

const PLANET_ORDER: Array[String] = ["kim", "moc", "thuy", "hoa", "tho", "trai_dat"]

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
		"name": "Hành tinh Kim",
		"subtitle": "Khởi đầu cơ khí ánh kim",
		"mechanic_desc": "Khối 🔒 sẽ tự mở khóa ngay khi khối số liền trước nó vào đúng chỗ",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH KIM",
		"guide_body": "• Chạm hoặc vuốt để trượt 1 hoặc cả hàng/cột khối số về đúng thứ tự từ 1 đến cuối.
• Luật Kim: Khối có biểu tượng 🔒 đang bị khóa chặt. Hãy đưa khối số nhỏ hơn liền kề (ví dụ số 4 để mở khóa số 5) về đúng vị trí đích để phá khóa!",
		"key_name": "Chìa Khóa Hành Tinh Kim",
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
		"name": "Hành tinh Mộc",
		"subtitle": "Khu rừng phát sáng cổ thụ",
		"mechanic_desc": "Ô gốc cây ✕ đứng cố định — hãy trượt vòng khéo léo quanh chúng",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH MỘC",
		"guide_body": "• Những ô mang ký hiệu ✕ là Gốc Cây Cổ Thụ cắm sâu xuống bàn cờ, không thể dịch chuyển.
• Hãy tận dụng khoảng trống xung quanh để luồn các khối số vòng qua gốc cây và xếp đúng vị trí.",
		"key_name": "Chìa Khóa Hành Tinh Mộc",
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
		"name": "Hành tinh Thủy",
		"subtitle": "Quần đảo pha lê lam ngọc",
		"mechanic_desc": "Mặt băng trơn đẩy trượt cực nhanh cả dãy khối theo dòng nước",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH THỦY",
		"guide_body": "• Bàn cờ 4×4 trên mặt nước băng trơn mượt!
• Luật Thủy: Khi đẩy một khối trên mặt băng, dòng nước sẽ cuốn cả dãy khối trượt mạnh cùng lúc — hãy tận dụng đà trượt để xếp nhanh từng hàng trên cùng trước.",
		"key_name": "Chìa Khóa Hành Tinh Thủy",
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
		"name": "Hành tinh Hỏa",
		"subtitle": "Lò luyện dung nham rực cháy",
		"mechanic_desc": "Hoàn thành trong giới hạn bước đi trước khi dung nham quá nhiệt",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH HỎA",
		"guide_body": "• Sức nóng dung nham giới hạn số lượt di chuyển của bạn!
• Mẹo: Mỗi lần trượt cả dãy 2–4 khối cùng lúc chỉ tính là 1 lượt đi duy nhất — hãy gom bước trượt thông minh để tiết kiệm lượt.",
		"key_name": "Chìa Khóa Hành Tinh Hỏa",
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
		"name": "Hành tinh Thổ",
		"subtitle": "Hẻm núi sa thạch cổ đại",
		"mechanic_desc": "Đá nặng ⇄ chỉ trượt ngang và ⇅ chỉ trượt dọc — tính trước đường đi",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH THỔ",
		"guide_body": "• Các phiến Đá Nặng cổ đại mang ký hiệu ⇄ chỉ trượt được theo phương NGANG, còn ⇅ chỉ trượt được theo phương DỌC.
• Đừng đẩy ô trống vào hướng vuông góc với phiến đá — hãy mở đường đúng trục để vượt qua!",
		"key_name": "Chìa Khóa Hành Tinh Thổ",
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
		"name": "Trái Đất",
		"subtitle": "Nơi Ngũ Hành hội tụ sự sống",
		"mechanic_desc": "Hội tụ toàn bộ luật Ngũ Hành — mở khóa Quyền Năng Hồi Sinh",
		"guide_title": "HƯỚNG DẪN — TRÁI ĐẤT",
		"guide_body": "• Chặng cuối hội tụ toàn bộ thử thách Ngũ Hành: Khối Khóa 🔒, Gốc Cây ✕, Đá Nặng ⇄/⇅ và Giới Hạn Lượt!
• Làm đầy thanh năng lượng sự sống để Koro nhận Quyền Năng Hồi Sinh cho Hành tinh Băng.",
		"key_name": "Quyền Năng Hồi Sinh Sự Sống",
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
var _levels_loaded_mode: String = ""
var current_difficulty: String = DIFFICULTY_EASY
var current_planet_id: String = "kim"
var current_level_num: int = 1

var progress: Dictionary = {}


static func _make_default_mode_progress() -> Dictionary:
	return {
		"unlocked_planet_index": 0,
		"keys_collected": [],
		"completed_levels": {},
		"life_restored": false,
		"highest_level": {
			"kim": 1, "moc": 1, "thuy": 1, "hoa": 1, "tho": 1, "trai_dat": 1
		},
	}


func _init_default_progress() -> void:
	progress = {
		"difficulty": DIFFICULTY_EASY,
		"seen_intro": false,
		"seen_guides": [],
		"hints_remaining": 5,
		"surge_charges": 0,
		"easy": _make_default_mode_progress(),
		"hard": _make_default_mode_progress(),
	}


func _ready() -> void:
	_init_default_progress()
	load_save()
	current_difficulty = str(progress.get("difficulty", DIFFICULTY_EASY))
	if current_difficulty != DIFFICULTY_EASY and current_difficulty != DIFFICULTY_HARD:
		current_difficulty = DIFFICULTY_EASY
	# Defer JSON level parsing until first requested (avoids cold-start stall before first frame)


func _ensure_levels_loaded() -> void:
	if _levels_loaded_mode == current_difficulty and not levels_db.is_empty():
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
	_levels_loaded_mode = ""
	levels_db = {}
	save_game()


func get_mode_progress(mode: String = "") -> Dictionary:
	var key := current_difficulty if mode.is_empty() else mode
	if not progress.has(key) or typeof(progress[key]) != TYPE_DICTIONARY:
		progress[key] = _make_default_mode_progress()
	return progress[key]


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return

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
		progress["easy"] = migrated
		progress["hard"] = _make_default_mode_progress()
		progress["seen_intro"] = bool(parsed.get("seen_intro", false))
		progress["seen_guides"] = parsed.get("seen_guides", [])
		progress["hints_remaining"] = int(parsed.get("hints_remaining", 5))
		progress["surge_charges"] = int(parsed.get("surge_charges", 0))
		progress["difficulty"] = DIFFICULTY_EASY
		return

	for k in parsed.keys():
		progress[k] = parsed[k]
	if not progress.has("easy") or typeof(progress["easy"]) != TYPE_DICTIONARY:
		progress["easy"] = _make_default_mode_progress()
	if not progress.has("hard") or typeof(progress["hard"]) != TYPE_DICTIONARY:
		progress["hard"] = _make_default_mode_progress()


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(progress, "\t"))
		f.close()


func get_planet_meta(planet_id: String) -> Dictionary:
	return PLANET_META.get(planet_id, PLANET_META["kim"])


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


func get_hints_remaining() -> int:
	return int(progress.get("hints_remaining", 5))


func consume_hint() -> bool:
	var cur := get_hints_remaining()
	if cur <= 0:
		return false
	progress["hints_remaining"] = cur - 1
	save_game()
	return true


func add_hints(amount: int) -> void:
	progress["hints_remaining"] = get_hints_remaining() + max(0, amount)
	save_game()


func has_seen_guide(planet_id: String) -> bool:
	return progress.get("seen_guides", []).has(planet_id)


func mark_guide_seen(planet_id: String) -> void:
	var seen: Array = progress.get("seen_guides", [])
	if not seen.has(planet_id):
		seen.append(planet_id)
		progress["seen_guides"] = seen
		save_game()


func complete_level(planet_id: String, level_num: int) -> Dictionary:
	var mp := get_mode_progress()
	var key := "%s_%d" % [planet_id, level_num]
	var comp_dict: Dictionary = mp.get("completed_levels", {})
	comp_dict[key] = true
	mp["completed_levels"] = comp_dict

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
			progress["hints_remaining"] = get_hints_remaining() + 2
			progress["surge_charges"] = get_surge_charges() + 2

		var p_idx := PLANET_ORDER.find(planet_id)
		if p_idx >= 0 and p_idx + 1 < PLANET_ORDER.size():
			mp["unlocked_planet_index"] = max(int(mp.get("unlocked_planet_index", 0)), p_idx + 1)
		elif planet_id == "trai_dat":
			mp["life_restored"] = true
			triggered_ending = true

	save_game()
	return {
		"awarded_key": awarded_key,
		"triggered_ending": triggered_ending,
		"is_planet_finished": (level_num >= total),
	}


const CHAPTER_KEY_POWER: Dictionary = {
	"moc": {
		"title": "⚡ Chìa Kim",
		"prompt": "⚡ Chạm nút Chìa Kim để tự trượt 6 bước và phá gốc cây ✕ cản đường!",
		"toast": "⚡ Quyền năng Chìa Kim: Tự trượt liên hoàn & mở đường qua gốc cây!",
	},
	"thuy": {
		"title": "⚡ Chìa Mộc",
		"prompt": "⚡ Chạm nút Chìa Mộc để dây leo tự động trượt liên thanh xếp khối!",
		"toast": "⚡ Quyền năng Chìa Mộc: Các khối tự trượt liên thanh theo dòng chảy!",
	},
	"hoa": {
		"title": "⚡ Chìa Thủy",
		"prompt": "⚡ Chạm nút Chìa Thủy để hạ nhiệt (+12 lượt đi) và tự trượt 5 bước!",
		"toast": "⚡ Quyền năng Chìa Thủy: +12 lượt đi & tự động trượt 5 bước!",
	},
	"tho": {
		"title": "⚡ Chìa Hỏa",
		"prompt": "⚡ Chạm nút Chìa Hỏa để nung chảy giải phóng trục mọi Đá Nặng ⇄/⇅!",
		"toast": "⚡ Quyền năng Chìa Hỏa: Giải phóng toàn bộ Đá Nặng & tự trượt 4 bước!",
	},
	"trai_dat": {
		"title": "⚡ Tự Giải",
		"prompt": "⚡ Hội tụ 5 Chìa Khóa! Chạm ⚡ để kích hoạt Ngũ Hành Tự Giải bàn cờ!",
		"toast": "⚡ Ngũ Hành Hội Tụ: Các khối tự động trượt về vị trí hoàn hảo!",
	},
}


func get_surge_charges() -> int:
	return int(progress.get("surge_charges", 0))


func consume_surge_charge() -> bool:
	var c := get_surge_charges()
	if c <= 0:
		return false
	progress["surge_charges"] = c - 1
	save_game()
	return true


func get_chapter_key_power(planet_id: String) -> Dictionary:
	return CHAPTER_KEY_POWER.get(planet_id, {})
