---
name: performance
description: >-
  Thiết lập HUD đo hiệu năng trực tiếp (PerfOverlay) và bộ Auto-Test kiểm tra Memory Leak, Orphan Nodes,
  FPS và Draw Calls cho dự án Godot 4. Sử dụng khi cần đo hiệu năng, săn rò rỉ bộ nhớ hoặc kiểm tra FPS/Draw Calls tự động.
---

# Godot 4 Performance & Memory Auto-Test

Quy trình chuẩn hóa đo hiệu năng trực tiếp trong lúc chơi thử (Debug HUD) và chạy kiểm tra tự động rò rỉ bộ nhớ, Orphan Nodes, FPS và Draw Calls trên Godot 4.

## Bước 1: Làm HUD đo hiệu năng trực tiếp (`scripts/debug/perf_overlay.gd`)

- Tạo script kế thừa `CanvasLayer` (`layer = 120`), đầu `_ready()` kiểm tra `if not OS.is_debug_build(): return` để tự tắt khi xuất bản Release.
- Mỗi `0.25s`, đọc các chỉ số qua `Performance.get_monitor(...)`:
  - FPS (`TIME_FPS`)
  - CPU ms (`TIME_PROCESS`)
  - Draw Calls (`RENDER_TOTAL_DRAW_CALLS_IN_FRAME`)
  - Static RAM (`MEMORY_STATIC`)
  - VRAM (`RENDER_VIDEO_MEM_USED`)
  - Nodes (`OBJECT_NODE_COUNT`) và Orphan Nodes (`OBJECT_ORPHAN_NODE_COUNT`)
- Đổi màu chữ theo ngưỡng:
  - Xanh: ổn định
  - Vàng: cảnh báo
  - Đỏ: `FPS < 50` hoặc `Draw Calls > 200` hoặc `Orphan > 0`
- Thêm phím tắt `F9` (ẩn/hiện HUD) và `F10` (in `print_orphan_nodes()` ra Output).
- Đăng ký `PerfOverlay` vào `[autoload]` trong `project.godot`.

## Bước 2: Dựng khung Auto-Test (`tests/perf_memory_auto_test.tscn` + `.gd`)

- Tạo scene gốc chỉ gồm 1 node `SceneHost` (để nạp và giải phóng lần lượt các scene cần test bằng `instantiate()` / `free()`) và 1 khung `Label` trên `CanvasLayer` để in trực tiếp kết quả `[PASS]` / `[FAIL]` ngay trên cửa sổ chạy thử.

## Bước 3: Viết 3 kịch bản test chạy nối tiếp tự động

1. **Warmup + Lấy mốc Baseline**:
   - Nạp thử 1 vòng các scene chính (ví dụ `StoryIntro`/`ModeHub` → `MainMenu` → `GameScene`) rồi xóa sạch để các cache font/shader ổn định, sau đó lưu mốc `base_ram` và `base_orphans`.
2. **Test 1 — Săn Memory Leak & Orphan Nodes (lặp 5 vòng)**:
   - Chuyển liên tiếp các scene chính → xóa sạch, chờ vài `process_frame` mỗi bước.
   - Kết thúc vòng 5, kiểm tra:
     - `orphan_delta == 0` (nếu `> 0` thì tự gọi `print_orphan_nodes()` để chỉ đích danh node rò rỉ).
     - `ram_delta <= 8 MB`.
3. **Test 2 & 3 — Đo FPS và Draw Calls khi vận hành (90 frame/màn)**:
   - **Menu / Level Screen**: giả lập thao tác chuyển tab/cuộn liên tục trong 90 frame, kiểm tra `avg_fps >= 52` và `max_draw_calls <= 200`.
   - **Gameplay**: mở màn chơi trong 90 frame, kiểm tra `avg_fps >= 52` và `max_draw_calls <= 200`.

## Bước 4: Kiểm tra nén VRAM ETC2/ASTC cho ảnh lớn (Mobile GPU RAM)

- Xác nhận trong `project.godot` mục `[rendering]` đã bật `textures/vram_compression/import_etc2_astc=true`.
- Rà soát tất cả ảnh nền / địa hình độ phân giải lớn (từ `1024px` trở lên, đặc biệt các ảnh Full HD `1920×1080`, `1920×540` trong `assets/textures/environments/backdrops/` và `grounds/`):
  - Trong file `.import`, đặt **`compress/mode=2`** (*VRAM Compressed* → nén ETC2/ASTC trên Android/iOS, giữ hình ảnh sắc nét trên màn Full HD đồng thời giảm ~4–6× dung lượng VRAM GPU).
  - Bật **`mipmaps/generate=true`** cho texture gắn trong không gian 3D để giảm răng cưa và băng thông GPU.
- Chạy `godot4 --headless --path . --import` sau khi sửa `.import` để tái tạo file `.ctex` đã nén (`"vram_texture": true`).

## Bước 5: Chạy kiểm tra ngay trên Godot

- Mở `tests/perf_memory_auto_test.tscn` trong Godot Editor và nhấn `F6` (hoặc chạy `godot4 --path . tests/perf_memory_auto_test.tscn -- --auto-quit --test-save` từ PowerShell) để tự động chạy hết các bài test (Leak/Orphans, FPS/Draw Calls, VRAM Compression) và xem báo cáo `PASSED` / `FAILED`.
- Khi chơi thử bình thường (`F5`), để sẵn `PerfOverlay` ở góc màn hình để soi tức thì FPS, Draw Calls, VRAM và Orphan Nodes ở mọi thao tác.
