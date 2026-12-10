---
name: godot-mobile-3d-audit
description: >-
  Kiểm tra và rà soát UI/UX cảm ứng (Bước 4) và quy trình tài nguyên 3D (Bước 5) cho game mobile 3D trong Godot 4.
  Sử dụng khi người dùng muốn audit, kiểm tra lại, rà soát dự án cũ, hoặc tối ưu giao diện cảm ứng, Safe Area, đa điểm,
  glTF/GLB import, nén texture ETC2/ASTC, vật liệu PBR, Mesh LOD, va chạm 3D hoặc animation trong Godot 4.
---

# Godot Mobile 3D Audit

Rà soát có hệ thống hai khâu dễ phát sinh lỗi nhất trên game mobile 3D làm bằng Godot 4: giao diện cảm ứng (UI/UX) và quy trình nhập tài nguyên 3D (3D Art Pipeline). Mục tiêu là phát hiện sớm lỗi hiển thị trên nhiều tỷ lệ màn hình, xung đột điều khiển đa điểm và các điểm nghẽn bộ nhớ/GPU trước khi tối ưu sâu hoặc phát hành.

## Khi nào sử dụng

- Người dùng yêu cầu kiểm tra lại (audit/review) một dự án game mobile 3D làm bằng Godot 4.
- Người dùng gặp lỗi UI bị méo, bị che bởi tai thỏ/đục lỗ, hoặc nút HUD chặn thao tác vuốt xoay camera 3D.
- Người dùng cần chuẩn hóa quy trình xuất/nhập model 3D (Blender sang Godot), giảm dung lượng RAM/VRAM hoặc sửa lỗi ghi đè khi re-import.

## Quy trình kiểm tra

Thực hiện lần lượt hai nhóm hạng mục dưới đây. Với mỗi hạng mục, yêu cầu người dùng cung cấp cấu hình hiện tại (hoặc đọc file `project.godot`, `.tscn`, `.import` nếu người dùng tải lên), xác định trạng thái **Đạt / Chưa đạt** và nêu cách sửa cụ thể.

### 1. Kiểm tra UI/UX và điều khiển cảm ứng (Bước 4)

- **Cấu hình Stretch Mode và Aspect:** Mở `Project Settings -> Display -> Window -> Stretch`. Xác nhận `Mode` dùng `canvas_items` và `Aspect` dùng `expand` (hoặc `keep_width`/`keep_height` khớp hướng cầm) để UI không bị kéo giãn trên màn hình dài (19.5:9, 20:9).
- **Xử lý vùng an toàn (Safe Area):** Xác nhận HUD và cụm nút bấm sử dụng `DisplayServer.get_display_safe_area()` trên Android/iOS để không bị cụm camera đục lỗ, tai thỏ hoặc thanh điều hướng che khuất.
- **Bố cục bằng Anchor và Container:** Kiểm tra các node `Control` đã neo đúng Anchor Preset và đặt trong `MarginContainer`, `HBoxContainer`/`VBoxContainer` thay vì đặt tọa độ `position` cố định, giúp UI tự thích ứng mọi độ phân giải.
- **Điều khiển cảm ứng và đa điểm (Multi-touch):** Kiểm tra nút gameplay ưu tiên `TouchScreenButton` (gắn thẳng vào `InputMap` qua thuộc tính `Action`) hoặc xử lý `InputEventScreenTouch`/`InputEventScreenDrag` tách biệt theo `event.index` để người chơi có thể vừa di chuyển vừa xoay camera cùng lúc.
- **Bộ lọc sự kiện chuột/chạm (Mouse Filter):** Kiểm tra các phần tử HUD không cần tương tác (`Label`, `TextureRect`, khung trang trí) đã đặt `Mouse -> Filter` thành `Ignore` để tránh chặn nhầm thao tác vuốt xoay camera 3D phía sau.
- **Kiểm thử vùng chạm ngón cái (Thumb Zone):** Xác nhận người dùng đã test trên điện thoại thật để đảm bảo kích thước nút đủ lớn, vị trí vừa tầm ngón tay cái và HUD không che khuất tầm nhìn nhân vật 3D.

### 2. Kiểm tra quy trình tài nguyên 3D (Bước 5)

- **Định dạng xuất và hệ trục tọa độ:** Xác nhận mô hình dùng định dạng glTF 2.0 (`.glb` hoặc `.gltf` tách texture) thay cho `.obj` (thiếu xương, animation, PBR). Kiểm tra hướng mặt trước nhân vật quay về `+Z` theo quy ước Godot (camera mặc định nhìn về `-Z`).
- **Scale, Pivot và Rest Pose:** Xác nhận mô hình đã Apply Scale `(1, 1, 1)`, đặt Pivot hợp lý (ví dụ ngay dưới chân nhân vật) và đưa `Skeleton3D` về đúng tư thế nghỉ (T-pose/Rest Pose) trước khi export để tránh lệch xương hoặc lỗi vật lý.
- **Dùng Inherited Scene (`.tscn`):** Kiểm tra dự án không chỉnh sửa trực tiếp file `.glb` gốc mà tạo `New Inherited Scene` để gắn script, `CollisionShape3D` và tùy chỉnh vật liệu, tránh mất cấu hình khi re-import từ Blender.
- **Nén Texture VRAM cho Mobile:** Kiểm tra trong `Project Settings -> Rendering -> Textures -> VRAM Compression` đã bật `Import ETC2 ASTC` và độ phân giải texture ở mức phù hợp cho mobile (thường 512px đến 1024px cho vật thể phụ) để tiết kiệm RAM và băng thông GPU.
- **Tối ưu Material và giảm Draw Calls:** Kiểm tra khả năng gộp texture (Texture Atlas) hoặc dùng `ORMMaterial3D` (gộp Occlusion, Roughness, Metallic vào 1 ảnh) nhằm giảm số lượng material. Tắt `Transparency` ở các vật liệu không cần trong suốt vì alpha blending rất nặng trên GPU di động.
- **Mesh LOD và hình va chạm (Collision):** Kiểm tra tùy chọn sinh LOD tự động (`Generate LODs`) trong Advanced Import Settings của `.glb` cho các mô hình lớn. Với vật thể di chuyển, xác nhận dùng hình va chạm nhẹ (`CapsuleShape3D`, `BoxShape3D`, Simplified Convex) thay cho Trimesh phức tạp.
- **Animation và tối ưu dung lượng:** Kiểm tra chế độ lặp (`Loop Mode`) trên `AnimationPlayer` và xác nhận đã bật nén track animation (`Optimizer`/`Compression`) trong cấu hình Import để giảm dung lượng bộ cài và tải CPU.

### 3. Tổng hợp kết quả kiểm tra

- Trình bày kết quả theo từng nhóm (Bước 4 và Bước 5), phân loại rõ các mục **Cần sửa ngay** (ảnh hưởng trực tiếp đến trải nghiệm chơi hoặc hiệu năng mobile) và **Nên cải thiện**.
- Với mỗi lỗi phát hiện được, đưa ra đường dẫn cấu hình chính xác trong Godot 4 hoặc đoạn GDScript mẫu ngắn gọn để người dùng áp dụng ngay.

## Lưu ý thường gặp

- Không nên dùng `Button` thông thường cho nút hành động trong gameplay 3D trên mobile vì dễ xung đột đa điểm; hãy dùng `TouchScreenButton` cho gameplay và giữ `Button` cho menu.
- Lỗi kéo camera bị "khựng" trên điện thoại thường bắt nguồn từ một node `Control` vô hình trong HUD đang để `Mouse Filter = Stop` thay vì `Ignore`.
- Quên bật `Import ETC2 ASTC` khiến game chạy mượt trên PC nhưng tiêu tốn rất nhiều RAM hoặc văng ứng dụng (crash) trên thiết bị Android tầm trung.
