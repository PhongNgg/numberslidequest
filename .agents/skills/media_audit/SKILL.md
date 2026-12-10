---
name: godot-android-media-audit
description: >-
  Kiểm tra và phát hiện toàn diện các lỗi exception, crash native (SIGSEGV, OOM) liên quan đến âm thanh
  (SFX, BGM, AudioStreamWAV, OpenSL ES) và hình ảnh (Texture2D, Image, VRAM, shader, case-sensitivity)
  khi xuất game Godot 4 sang Android. Sử dụng khi người dùng muốn rà soát, audit lỗi crash/exception
  âm thanh hoặc hình ảnh cho Android.
---

# Godot Android Media Audit

Skill rà soát mã nguồn và cấu hình Godot 4 để phát hiện sớm các lỗi exception, rò rỉ bộ nhớ (OOM) và crash native (SIGSEGV) liên quan đến âm thanh (SFX/BGM) và hình ảnh/texture trên thiết bị Android.

## Khi nào sử dụng

- Người dùng yêu cầu kiểm tra các lỗi crash, exception, SIGSEGV, hoặc OOM có thể xảy ra với SFX, nhạc nền, hoặc hình ảnh trên Android.
- Trước khi build APK/AAB phát hành lên Google Play Store hoặc sau khi nhận crash log liên quan đến `libwilhelm.so`, `libaudioclient.so`, `libGLESv2`, `ImageTexture`, `AudioStreamWAV`.

## Quy trình kiểm tra

### Bước 1: Thu thập cấu hình và phạm vi mã nguồn

1. Đọc `project.godot` để xác định phiên bản Godot (`config/features`), renderer (`gl_compatibility` / `mobile`), cấu hình nén texture Android (`rendering/textures/vram_compression/import_etc2_astc`), và các singleton Autoload quản lý audio/asset.
2. Kiểm tra `default_bus_layout.tres` và `export_presets.cfg` (các bộ lọc `include_filter` / `exclude_filter`, kiến trúc ABI, tài nguyên thừa từ addons).
3. Quét danh sách các script liên quan đến audio (`AudioStreamPlayer`, `AudioStreamWAV`, `AudioServer`, `ProceduralAudio*`) và hình ảnh (`Image`, `ImageTexture`, `Texture2D`, `SubViewport`, `ShaderMaterial`, `load(`, `preload(`).

### Bước 2: Kiểm tra lỗi & crash Âm thanh (SFX / BGM)

Kiểm tra lần lượt các điểm sau và ghi nhận vị trí `file:dòng`:

1. **Tràn bộ đệm `AudioStreamWAV` (SIGSEGV trên OpenSL ES `libwilhelm.so`)**:
   - Kiểm tra xem `PackedByteArray` của `AudioStreamWAV` được tạo bằng code có vùng đệm zero-padding ở cuối (tối thiểu 32–64 sample, và thêm head-padding với âm thanh lặp) để tránh resampler đọc tràn biên chạm Scudo guard page hay không.
   - Khi `loop_mode != AudioStreamWAV.LOOP_DISABLED`, kiểm tra `loop_end` phải nhỏ hơn hoặc bằng `head_pad + sample_count - 1` (không đặt bằng `samples.size()` nếu không có padding).
   - Kiểm tra `mix_rate` (ưu tiên 44100 hoặc 48000 Hz) và `pitch_scale` có được kẹp an toàn (ví dụ `0.5` đến `1.8` hoặc khoảng kiểm soát tốt) để tránh nội suy quá mức.
2. **Xung đột luồng `AudioStreamPlayer`**:
   - Phát hiện trường hợp ghi đè `player.stream = ...` khi `player.playing == true` mà không gọi `player.stop()` trước.
   - Kiểm tra xem việc phát SFX liên tục có giới hạn pool player hay tạo node mới liên tục gây quá tải kênh âm thanh Android.
   - Kiểm tra mọi lời gọi `AudioServer.get_bus_index(...)` đều kiểm tra `>= 0` trước khi dùng `set_bus_mute` hoặc `set_bus_volume_db`.
3. **Vòng đời Android & Audio Focus**:
   - Kiểm tra hàm `_notification(what)` trong trình quản lý audio xem có tạm dừng BGM (`stream_paused = true`) và dừng SFX khi nhận `NOTIFICATION_APPLICATION_PAUSED` / `NOTIFICATION_APPLICATION_FOCUS_OUT` hay không, nhằm tránh xung đột với WebView/Video Ads (AdMob) hoặc cuộc gọi đến.
   - Kiểm tra đồng bộ với `AdManager` khi mở quảng cáo toàn màn hình (Interstitial / Rewarded).
4. **Null / Thiếu file hoặc key âm thanh**:
   - Kiểm tra `ResourceLoader.exists()` hoặc từ điển `_sfx_bank.has(key)` / `.get(key, null)` trước khi gán `stream` và gọi `play()`.
   - Đối chiếu toàn bộ tên SFX được phát trong game với danh sách key trong `_sfx_bank`.

### Bước 3: Kiểm tra lỗi & crash Hình ảnh / Texture

Kiểm tra lần lượt các điểm sau và ghi nhận vị trí `file:dòng`:

1. **Phân biệt chữ hoa/thường & `null` từ `load()` (Android case-sensitive)**:
   - Đối chiếu đường dẫn chuỗi trong `load(...)` / `preload(...)` với tên file thật trong dự án; cảnh báo nếu sai hoa/thường vì sẽ chạy được trên Windows nhưng trả về `null` và crash trên Android.
   - Kiểm tra mọi kết quả `load(...)` động phải check `!= null` trước khi gán vào `Sprite2D.texture` hoặc `TextureRect.texture`.
2. **Tràn RAM / VRAM (Out Of Memory - OOM)**:
   - Kiểm tra `project.godot` đã bật `rendering/textures/vram_compression/import_etc2_astc=true` chưa và rà soát file `.import` của ảnh gameplay (`compress/mode=2`).
   - Cảnh báo các ảnh lớn hơn `2048x2048` hoặc `SubViewport` có kích thước quá lớn/bằng `0`.
   - Phát hiện rò rỉ bộ nhớ: gọi `Image.create(...)` hoặc `ImageTexture.create_from_image(...)` bên trong `_process()`, `_physics_process()`, hàm vẽ lặp lại hoặc mỗi lần mở popup/level mà không cache lại.
3. **Lỗi `Image` & GPU Texture trên Mobile**:
   - Kiểm tra các thao tác đọc/sửa pixel (`get_pixel()`, `set_pixel()`, `blit_rect()`) trên kết quả của `texture.get_image()`: trên Android khi texture đã nén VRAM (ETC2/ASTC), `get_image()` có thể trả về `null` hoặc báo lỗi nếu chưa `decompress()` hoặc không kiểm tra `img != null` / `not img.is_empty()`.
   - Kiểm tra `Image.create` / `resize` đảm bảo `width > 0` và `height > 0` để tránh crash native.
   - Kiểm tra shader (`hint_screen_texture`, `BackBufferCopy`, `ShaderMaterial.new()` trong vòng lặp) để tránh nghẽn băng thông GPU hoặc rò rỉ tài nguyên trên OpenGL ES (`gl_compatibility`).
4. **Cập nhật Texture từ Thread phụ**:
   - Phát hiện nếu có code tạo hoặc cập nhật `ImageTexture` / `RenderingServer` từ `Thread` / `WorkerThreadPool` mà không qua `call_deferred()`.

### Bước 4: Tổng hợp báo cáo & Cách khắc phục

Trình bày kết quả theo 3 mức độ rõ ràng:

- **`[CRITICAL - Crash / SIGSEGV]`**: Lỗi chắc chắn hoặc có nguy cơ cao gây sập app native trên Android.
- **`[HIGH - Exception / OOM]`**: Lỗi gây văng app do `null`, tràn VRAM/RAM, hoặc sai khác hệ thống tệp Android.
- **`[MEDIUM - Cảnh báo tối ưu]`**: Điểm cần cải thiện để ổn định trên máy Android cấu hình thấp.

Với mỗi lỗi, ghi rõ `file:dòng`, nguyên nhân gốc rễ trên Android và đoạn code hoặc thiết lập sửa cụ thể.

## Gotchas

- Không chỉ kiểm tra file `.gd`, cần kiểm tra cả `project.godot`, `export_presets.cfg`, `default_bus_layout.tres` và các file `.import` nếu nghi ngờ cấu hình nén texture bị tắt hoặc đóng gói thừa tài nguyên mẫu từ addon.
- Trên Windows, `load("res://Assets/Icon.png")` vẫn chạy bình thường dù file tên là `icon.png`, nhưng lên Android sẽ trả về `null` ngay lập tức.
- Không đề xuất sửa đổi làm mất tính tương thích của `AdManager`, `SaveManager` hay cơ chế procedural audio nếu dự án đang dùng âm thanh tự tổng hợp.
