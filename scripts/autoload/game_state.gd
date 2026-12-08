extends Node

const SAVE_PATH := "user://koro_save.json"
const LEVELS_PATH := "res://data/levels.json"

const PLANET_ORDER: Array[String] = ["kim", "moc", "thuy", "hoa", "tho", "trai_dat"]

const PLANET_META: Dictionary = {
	"kim": {
		"chapter": 1,
		"bg_texture": "res://assets/textures/01_backdrops/bg_planet_kim.webp",
		"planet_sprite": "res://assets/textures/03_planets/planet_kim.webp",
		"ribbon_texture": "res://assets/textures/03_chapter_ribbons/ribbon_ch1_kim.webp",
		"ribbon_safe_anchors": [0.16, 0.30, 0.84, 0.70],
		"ribbon_text_color": Color(1.0, 0.96, 0.76, 1.0),
		"ribbon_outline_color": Color(0.06, 0.13, 0.20, 1.0),
		"ribbon_outline_size": 12,
		"ribbon_arch_ratio": 0.18,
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
		"ribbon_safe_anchors": [0.11, 0.33, 0.89, 0.78],
		"ribbon_text_color": Color(1.0, 0.98, 0.88, 1.0),
		"ribbon_outline_color": Color(0.07, 0.17, 0.11, 1.0),
		"ribbon_outline_size": 12,
		"ribbon_arch_ratio": 0.22,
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
		"ribbon_safe_anchors": [0.12, 0.24, 0.88, 0.76],
		"ribbon_text_color": Color(1.0, 1.0, 1.0, 1.0),
		"ribbon_outline_color": Color(0.04, 0.21, 0.33, 1.0),
		"ribbon_outline_size": 12,
		"ribbon_arch_ratio": 0.22,
		"name": "Hành tinh Thủy",
		"subtitle": "Quần đảo pha lê lam ngọc",
		"mechanic_desc": "Mặt băng trơn đẩy trượt cực nhanh cả dãy khối theo dòng nước",
		"guide_title": "HƯỚNG DẪN — HÀNH TINH THỦY",
		"guide_body": "• Bàn cờ mở rộng tối đa lên 5×5 trên mặt nước băng trơn mượt!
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
		"ribbon_safe_anchors": [0.14, 0.28, 0.86, 0.72],
		"ribbon_text_color": Color(1.0, 0.95, 0.78, 1.0),
		"ribbon_outline_color": Color(0.08, 0.04, 0.03, 1.0),
		"ribbon_outline_size": 12,
		"ribbon_arch_ratio": 0.20,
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
		"ribbon_safe_anchors": [0.15, 0.30, 0.85, 0.78],
		"ribbon_text_color": Color(1.0, 0.98, 0.92, 1.0),
		"ribbon_outline_color": Color(0.24, 0.13, 0.04, 1.0),
		"ribbon_outline_size": 12,
		"ribbon_arch_ratio": 0.16,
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
		"ribbon_safe_anchors": [0.16, 0.39, 0.84, 0.83],
		"ribbon_text_color": Color(1.0, 0.98, 0.88, 1.0),
		"ribbon_outline_color": Color(0.05, 0.17, 0.29, 1.0),
		"ribbon_outline_size": 12,
		"ribbon_arch_ratio": 0.18,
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
var current_planet_id: String = "kim"
var current_level_num: int = 1

var progress: Dictionary = {
	"seen_intro": false,
	"unlocked_planet_index": 0,
	"keys_collected": [],
	"seen_guides": [],
	"hints_remaining": 5,
	"surge_charges": 0,
	"life_restored": false,
	"stars": {},
	"highest_level": {
		"kim": 1, "moc": 1, "thuy": 1, "hoa": 1, "tho": 1, "trai_dat": 1
	},
}


func _ready() -> void:
	_load_levels_db()
	load_save()


func _load_levels_db() -> void:
	if not FileAccess.file_exists(LEVELS_PATH):
		push_error("Missing levels database: " + LEVELS_PATH)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LEVELS_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		levels_db = parsed


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		for k in parsed.keys():
			progress[k] = parsed[k]


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(progress, "	"))
		f.close()


func get_planet_meta(planet_id: String) -> Dictionary:
	return PLANET_META.get(planet_id, PLANET_META["kim"])


func get_planet_levels(planet_id: String) -> Array:
	if levels_db.has("planets") and levels_db["planets"].has(planet_id):
		return levels_db["planets"][planet_id]["levels"]
	return []


func get_level_data(planet_id: String, level_num: int) -> Dictionary:
	var lvls := get_planet_levels(planet_id)
	var idx := clampi(level_num - 1, 0, max(0, lvls.size() - 1))
	if lvls.size() > 0:
		return lvls[idx]
	return {"level": 1, "size": 4, "board": [1,2,3,4,5,6,7,8,9,10,11,12,13,14,0,15], "par_moves": 10, "is_boss": false, "modifiers": {}}


func get_total_levels(planet_id: String) -> int:
	return max(1, get_planet_levels(planet_id).size())


func get_planet_key_energy_ratio(planet_id: String) -> float:
	# Returns 0.0..1.0 energy fill toward the planet's Key (without exposing level numbers)
	var total := get_total_levels(planet_id)
	if progress.get("keys_collected", []).has(planet_id):
		return 1.0
	var completed := 0
	var stars_dict: Dictionary = progress.get("stars", {})
	for lv in range(1, total + 1):
		if int(stars_dict.get("%s_%d" % [planet_id, lv], 0)) > 0:
			completed += 1
	return clampf(float(completed) / float(total), 0.0, 1.0)


func is_planet_unlocked(planet_id: String) -> bool:
	var idx := PLANET_ORDER.find(planet_id)
	return idx >= 0 and idx <= int(progress.get("unlocked_planet_index", 0))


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


func complete_level(planet_id: String, level_num: int, stars_earned: int) -> Dictionary:
	var key := "%s_%d" % [planet_id, level_num]
	var stars_dict: Dictionary = progress.get("stars", {})
	stars_dict[key] = max(int(stars_dict.get(key, 0)), stars_earned)
	progress["stars"] = stars_dict

	var total := get_total_levels(planet_id)
	var hl: Dictionary = progress.get("highest_level", {})
	var cur_high := int(hl.get(planet_id, 1))
	if level_num >= cur_high and level_num < total:
		hl[planet_id] = level_num + 1
	progress["highest_level"] = hl

	var awarded_key := false
	var triggered_ending := false

	if level_num >= total:
		var keys: Array = progress.get("keys_collected", [])
		if not keys.has(planet_id):
			keys.append(planet_id)
			progress["keys_collected"] = keys
			awarded_key = true
			# Award +2 Hints AND +2 Key Surge charges so player can immediately unleash the new Key Power in the next chapter!
			progress["hints_remaining"] = get_hints_remaining() + 2
			progress["surge_charges"] = get_surge_charges() + 2

		var p_idx := PLANET_ORDER.find(planet_id)
		if p_idx >= 0 and p_idx + 1 < PLANET_ORDER.size():
			progress["unlocked_planet_index"] = max(int(progress.get("unlocked_planet_index", 0)), p_idx + 1)
		elif planet_id == "trai_dat":
			progress["life_restored"] = true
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
