# Koro: Number Slide Quest (Godot 4.7.2 — Android 3D)

## Hướng dẫn mở & chạy ngay
1. Giải nén file `koro_number_slide_quest_godot472.zip`.
2. Mở **Godot 4.7.2 (Standard)** → chọn **Import** → trỏ tới file `project.godot`.
3. Nhấn **F5** để chơi thử ngay (đã bật `emulate_touch_from_mouse`, hỗ trợ cả chạm và vuốt chuột/ngón tay).

## Cấu trúc project
- `scenes/story/story_intro.tscn`: Màn hình dẫn chuyện hiệu ứng chạy chữ Typewriter + Ken Burns.
- `scenes/map/planet_map_3d.tscn`: Bản đồ vũ trụ 3D 6 hành tinh (Kim, Mộc, Thủy, Hỏa, Thổ, Trái Đất) + phi thuyền di chuyển + chọn màn 1..40.
- `scenes/gameplay/gameplay_3d.tscn`: Bàn cờ 3D kích thước lớn (tự căn khung 90% chiều ngang màn hình dọc), trượt đa khối, hiệu ứng làn sóng chiến thắng, nhận chìa khóa, gợi ý nước đi.
- `scenes/ending/ending_revive.tscn`: Cảnh kết thúc hồi sinh Hành tinh Băng với `planet_revive.gdshader` lan tỏa năng lượng xanh.
- `data/levels.json`: 220 màn chơi được sinh sẵn bằng thuật toán Reverse Random Walk (100% khả giải).
- `assets/textures/`: Bộ sprite tách nền RGBA sạch (`koro_idle`, `koro_celebrate`, `koro_portrait`, `key_elemental`, `seed_of_life`) và ảnh nền 1080x1920 không chữ.
- `assets/audio/`: 6 hiệu ứng âm thanh WAV (trượt khối, khớp ô, gõ chữ, chiến thắng, nhận chìa khóa, hồi sinh).

## Xuất file APK/AAB cho Android
1. Vào **Project → Export** (đã cấu hình sẵn preset **Android** ARM64 + nén texture ETC2/ASTC).
2. Cài đặt Android Export Templates cho Godot 4.7.2 và chọn đường dẫn Android SDK + Debug Keystore trong **Editor Settings → Export → Android**.
3. Nhấn **Export Project** để tạo file `.apk` cài thẳng lên điện thoại Android.
