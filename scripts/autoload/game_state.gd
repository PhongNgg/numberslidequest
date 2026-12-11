extends Node

const SAVE_PATH := "user://koro_save.json"
const TEST_SAVE_PATH := "user://test_save.json"
var save_path: String = SAVE_PATH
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
	"easy": {"hints": 2, "surges": 2},
	"hard": {"hints": 4, "surges": 4},
}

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
		"name": "Hành tinh Kim",
		"subtitle": "Khởi đầu cơ khí ánh kim",
		"mechanic_desc": "Khối Khóa Kim tự mở khi khối số liền trước vào đúng vị trí đích",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH KIM",
		"guide_body": "[color=#FFE699][b]Mục tiêu:[/b][/color] Xếp các số từ [b]1 đến 8[/b] theo thứ tự (trái sang phải, trên xuống dưới).
[color=#80E8FF][b]Cách trượt:[/b][/color] Chạm vào khối cùng hàng hoặc cột với ô trống để trượt.
[color=#FFE699][b]Khối bị khóa:[/b][/color] Mở khi bạn đặt số đứng trước nó (VD: số [b]4[/b] mở số [b]5[/b]) [b]ngay bên trái khối khóa[/b] hoặc về [b]đúng ô của nó[/b]. Chạm khối khóa để xem gợi ý!",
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
		"mechanic_desc": "Ô khung gỗ đan chéo đứng cố định — hãy trượt vòng khéo léo quanh chúng",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH MỘC",
		"guide_body": "[color=#FFE699][b]Mục tiêu:[/b][/color] Xếp các khối số theo thứ tự từ trái sang phải, trên xuống dưới.
[color=#80E8FF][b]Ô gỗ cố định:[/b][/color] Ô có khung gỗ đan chéo đứng yên hoàn toàn, không thể trượt qua.
[color=#FFE699][b]Mẹo:[/b][/color] Hãy trượt các khối số đi vòng quanh ô gỗ để đưa về đúng vị trí.",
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
		"guide_body": "[color=#FFE699][b]Bàn cờ 4×4:[/b][/color] Xếp các số từ [b]1 đến 15[/b] theo thứ tự, để trống góc dưới phải.
[color=#80E8FF][b]Mặt băng trơn:[/b][/color] Chạm vào khối ở xa ô trống sẽ đẩy trượt nhanh cả dãy cùng lúc.
[color=#FFE699][b]Mẹo:[/b][/color] Xếp xong hàng [b]1–2–3–4[/b] trước rồi mới xếp các hàng dưới.",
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
		"mechanic_desc": "Lò dung nham giới hạn số lượt đi — tính toán từng bước trượt khéo léo",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH HỎA",
		"guide_body": "[color=#FFE699][b]Bàn cờ 4×4 (Giới hạn lượt):[/b][/color] Xếp số [b]1 đến 15[/b] trước khi hết lượt dung nham!\n[color=#80E8FF][b]Mẹo giải nhanh:[/b][/color] Xếp gọn [b]hàng trên cùng[/b] trước rồi đến [b]cột bên trái[/b]. Nếu suýt thắng khi hết lượt, bạn có thể dùng [b]Năng lượng[/b] hoặc xem gợi ý để nhận thêm lượt!",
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
		"mechanic_desc": "Đá Nặng mang mũi tên ngang chỉ trượt ngang, mũi tên dọc chỉ trượt dọc",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH THỔ",
		"guide_body": "[color=#FFE699][b]Bàn cờ 5×5:[/b][/color] Xếp các số từ [b]1 đến 24[/b] theo đúng thứ tự.
[color=#80E8FF][b]Đá Nặng 1 chiều:[/b][/color] Xem mũi tên ở góc trên phải của khối đá:
• Mũi tên [b]NGANG[/b]: chỉ trượt trái / phải.
• Mũi tên [b]DỌC[/b]: chỉ trượt lên / xuống.",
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
		"mechanic_desc": "Hội tụ các cơ chế Ngũ Hành — mở khóa Quyền Năng Hồi Sinh",
		"guide_title": "HƯỚNG DẪN — TRÁI ĐẤT",
		"guide_body": "[color=#FFE699][b]Chặng cuối 5×5:[/b][/color] Kết hợp các khối đặc biệt đã gặp ở 5 hành tinh trước:
• [color=#FFE699][b]Khối khóa:[/b][/color] Đặt số đứng trước nó ngay bên trái hoặc về đúng ô để mở.
• [color=#80E8FF][b]Ô gỗ:[/b][/color] Đứng yên cố định.   • [color=#FFE699][b]Đá mũi tên:[/b][/color] Chỉ trượt 1 chiều.",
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
		"level_stats": {},
		"life_restored": false,
		"surge_charges": 0,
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
		"easy": _make_default_mode_progress(),
		"hard": _make_default_mode_progress(),
	}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--test-save":
			save_path = TEST_SAVE_PATH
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


func set_save_path(path: String) -> void:
	if path.is_empty():
		return
	save_path = path


func load_save() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(save_path))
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
		migrated["surge_charges"] = maxi(0, int(parsed.get("surge_charges", 0)))
		progress["easy"] = migrated
		progress["hard"] = _make_default_mode_progress()
		progress["seen_intro"] = bool(parsed.get("seen_intro", false))
		progress["seen_guides"] = parsed.get("seen_guides", [])
		progress["hints_remaining"] = int(parsed.get("hints_remaining", 5))
		progress["difficulty"] = DIFFICULTY_EASY
		return

	for k in parsed.keys():
		progress[k] = parsed[k]
	if not progress.has("easy") or typeof(progress["easy"]) != TYPE_DICTIONARY:
		progress["easy"] = _make_default_mode_progress()
	if not progress.has("hard") or typeof(progress["hard"]) != TYPE_DICTIONARY:
		progress["hard"] = _make_default_mode_progress()

	# Migrate legacy shared top-level surge_charges into per-mode buckets once
	var easy_mp: Dictionary = progress["easy"]
	var hard_mp: Dictionary = progress["hard"]
	if not easy_mp.has("surge_charges") and not hard_mp.has("surge_charges"):
		var legacy_surges := maxi(0, int(progress.get("surge_charges", 0)))
		var saved_mode := str(progress.get("difficulty", DIFFICULTY_EASY))
		if saved_mode != DIFFICULTY_HARD:
			saved_mode = DIFFICULTY_EASY
		easy_mp["surge_charges"] = legacy_surges if saved_mode == DIFFICULTY_EASY else 0
		hard_mp["surge_charges"] = legacy_surges if saved_mode == DIFFICULTY_HARD else 0
	else:
		if not easy_mp.has("surge_charges"):
			easy_mp["surge_charges"] = 0
		if not hard_mp.has("surge_charges"):
			hard_mp["surge_charges"] = 0
	progress.erase("surge_charges")


func save_game() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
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


func add_surge_charges(amount: int, mode: String = "") -> void:
	var mp := get_mode_progress(mode)
	mp["surge_charges"] = maxi(0, int(mp.get("surge_charges", 0))) + maxi(0, amount)
	save_game()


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

		var p_idx := PLANET_ORDER.find(planet_id)
		if p_idx >= 0 and p_idx + 1 < PLANET_ORDER.size():
			mp["unlocked_planet_index"] = max(int(mp.get("unlocked_planet_index", 0)), p_idx + 1)
		elif planet_id == "trai_dat":
			mp["life_restored"] = true
			triggered_ending = true

	if reward_hints > 0:
		progress["hints_remaining"] = get_hints_remaining() + reward_hints
	if reward_surges > 0:
		mp["surge_charges"] = get_surge_charges() + reward_surges

	save_game()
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
	}


const CHALLENGE_CHAPTER_GUIDES: Dictionary = {
	"kim": {
		"title": "HƯỚNG DẪN — HÀNH TINH KIM",
		"body": "[color=#FFE699][b]Bàn cờ 3×3 (Thử Thách):[/b][/color] Xếp số [b]1 đến 8[/b] theo thứ tự. Khối bị khóa xuất hiện ngay từ màn đầu!\n[color=#80E8FF][b]Cách mở khóa:[/b][/color] Đặt số đứng trước nó (VD: số [b]7[/b] mở số [b]8[/b]) [b]ngay bên trái khối khóa[/b] hoặc đưa về [b]đúng ô của nó[/b].\n[color=#FFE699][b]Mẹo:[/b][/color] Chạm khối khóa để làm sáng số cần xếp và ô đích!",
	},
	"moc": {
		"title": "HƯỚNG DẪN — HÀNH TINH MỘC",
		"body": "[color=#FFE699][b]Bàn cờ 4×4 (Thử Thách):[/b][/color] Xếp các khối số theo thứ tự từ trái sang phải, trên xuống dưới.\n[color=#80E8FF][b]Ô gỗ cố định:[/b][/color] Khung gỗ đan chéo đứng yên cố định, không thể trượt qua.\n[color=#FFE699][b]Mẹo:[/b][/color] Luồn các khối số vòng quanh ô gỗ để xếp gọn từng hàng và cột.",
	},
	"thuy": {
		"title": "HƯỚNG DẪN — HÀNH TINH THỦY",
		"body": "[color=#FFE699][b]Bàn cờ 4×4 (Thử Thách):[/b][/color] Mặt băng trượt nhanh cả dãy, kèm thêm [b]Khối bị khóa[/b] ở các màn cao.\n[color=#80E8FF][b]Cách mở khóa:[/b][/color] Đặt số đứng trước khối khóa [b]ngay bên trái nó[/b] hoặc về [b]đúng ô đích[/b] (chạm khối khóa để xem gợi ý).\n[color=#FFE699][b]Mẹo:[/b][/color] Xếp hàng trên cùng trước để mở rộng khoảng trống.",
	},
	"hoa": {
		"title": "HƯỚNG DẪN — HÀNH TINH HỎA",
		"body": "[color=#FFE699][b]Bàn cờ 5×5 (Thử Thách — Giới hạn lượt):[/b][/color] Kết hợp [b]Ô gỗ cố định[/b], [b]Khối bị khóa[/b] và [b]giới hạn lượt dung nham[/b]!\n[color=#80E8FF][b]Cách chơi:[/b][/color] Trượt vòng qua ô gỗ; đặt số đứng trước [b]ngay bên trái khối khóa[/b] hoặc về [b]đúng ô[/b] để mở khóa trước khi hết lượt.\n[color=#FFE699][b]Mẹo:[/b][/color] Vượt màn Khó / Siêu Khó / Cực Khó nhận thưởng [b]gấp đôi[/b] Gợi ý & Năng lượng!",
	},
	"tho": {
		"title": "HƯỚNG DẪN — HÀNH TINH THỔ",
		"body": "[color=#FFE699][b]Bàn cờ 5×5 (Thử Thách):[/b][/color] Có tới [b]2 Đá Nặng 1 chiều[/b] ngay từ màn đầu tiên!\n[color=#80E8FF][b]Luật Đá Nặng:[/b][/color] Xem mũi tên ở góc trên phải của khối đá:\n• Mũi tên [b]NGANG[/b]: chỉ trượt trái / phải.\n• Mũi tên [b]DỌC[/b]: chỉ trượt lên / xuống.",
	},
	"trai_dat": {
		"title": "HƯỚNG DẪN — TRÁI ĐẤT",
		"body": "[color=#FFE699][b]Chặng cuối 5×5 (Thử Thách):[/b][/color] Hội tụ cả 3 thử thách khó nhất trên cùng bàn cờ:\n• [color=#FFE699][b]Khối khóa:[/b][/color] Đặt số đứng trước nó ngay bên trái hoặc về đúng ô để mở.\n• [color=#80E8FF][b]Ô gỗ:[/b][/color] Đứng yên cố định.   • [color=#FFE699][b]2 Đá mũi tên:[/b][/color] Chỉ trượt 1 chiều.",
	},
}


func get_chapter_guide(planet_id: String, difficulty: String = "") -> Dictionary:
	var mode := current_difficulty if difficulty.is_empty() else difficulty
	if mode == DIFFICULTY_HARD and CHALLENGE_CHAPTER_GUIDES.has(planet_id):
		return CHALLENGE_CHAPTER_GUIDES[planet_id]
	var meta := get_planet_meta(planet_id)
	return {
		"title": str(meta.get("guide_title", "HƯỚNG DẪN")),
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
	return true
