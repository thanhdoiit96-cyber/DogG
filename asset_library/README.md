# Thư viện model Red Mesa

Mở [index.html](index.html) bằng Chrome hoặc Edge ngay trên máy. Trang đầu gợi ý 27 model cho sân tập. Gõ tên tiếng Anh, tiếng Việt hoặc mã trang bị để tìm trên toàn kho. Chọn **GLB** để lưu một file, **Chép đường dẫn** để lấy đường dẫn tương đối trong thư viện, hoặc **Nguồn** để xem xuất xứ.

## Chọn model cho demo

1. Bấm vào ảnh hoặc checkbox ở góc phải để chọn và bỏ chọn. Lựa chọn được nhớ trong cùng trình duyệt nếu trình duyệt cho phép lưu cục bộ. Đặt lại bộ lọc vẫn giữ danh sách.
2. Mở **Đã chọn** để xem lại. Có thể đổi mục **Thay trong demo** nếu muốn dùng model cho một món cụ thể. Để **Chưa chỉ định** cho những mẫu chưa có vị trí phù hợp.
3. Bấm **Lưu cho demo** để tải `red_mesa_selection.json` chứa toàn bộ lựa chọn, kể cả những model bị ẩn bởi bộ lọc. Gửi file trong chat hoặc đặt vào thư mục `asset_library` và báo đã chọn xong. Nút này chỉ xuất danh sách, chưa thay đổi game.

## Dùng với Godot

1. Giữ `.gdignore` ở đây. Dự án đang xuất mọi tài nguyên Godot nhận diện, vì thế kho được để riêng.
2. Chép từng GLB cần dùng ra thư mục dự án, chẳng hạn `res://assets/gear/pack1.glb`. Mọi texture cần thiết đã nằm trong GLB.
3. Đợi Godot import rồi kéo model vào scene thử. Dùng một Node3D cha để chỉnh hướng, tỉ lệ và điểm gắn. Với trang bị đeo trên nhân vật, kiểm tra tư thế đứng, ngồi và nằm trước khi chốt BoneAttachment3D.
4. Kiểm tra collision riêng cho vật thể trên bản đồ. Một số nhà chỉ có vỏ ngoài. Các bộ đường, phương tiện và nhà có cả linh kiện rời. Hãy đo kích thước thực tế của mỗi bộ trước khi ráp chung.

[red_mesa.json](red_mesa.json) là danh sách gợi ý ban đầu. [red_mesa_selection.json](red_mesa_selection.json) lưu 70 mẫu được chọn cho bản demo. Mở **F3** trong game để đổi ngoại hình. Khi có lựa chọn mới, cập nhật bảng ghép trong [field_kit.gd](../field_kit.gd) trước khi dựng lại mesh và ảnh theo [hướng dẫn](../README.md).

## Thành phần

| Thư mục | GLB | Ví dụ |
|---|---:|---|
| 01_weapons | 116 | Súng trường, SMG, shotgun, súng lục, súng bắn tỉa, lựu đạn, cận chiến |
| 02_attachments | 27 | Ống ngắm, chấm đỏ, laser, tay cầm, băng đạn, đầu nòng, báng |
| 03_gear | 50 | Mũ, giáp, ba lô, thuốc, đạn, dụng cụ sinh tồn |
| 04_vehicles | 218 | Ô tô, bán tải, tàu, thuyền và linh kiện |
| 05_buildings | 436 | Nhà phố, nông trại, công nghiệp và bộ phận lắp ghép |
| 06_nature | 413 | Xương rồng, cây, bụi cỏ, đá và địa hình |
| 07_props | 207 | Nội thất, thùng, rào chắn, đồ cắm trại |
| 08_roads | 366 | Đường, giao lộ và chi tiết đường |
| 09_characters | 4 | Nhân vật mẫu |

Tổng cộng 1.837 file GLB có SHA-256 khác nhau. Con số tính cả biến thể màu, module và file chứa nhiều mesh. Ảnh thu nhỏ là ảnh minh họa tĩnh, có thể khác vật liệu và tư thế trong engine. Số tam giác tính trên mesh lưu trong file, chưa nhân theo số lần đặt trong scene. Một số cụm cây, nhà và nhân vật có nhiều tam giác hơn hẳn các món trang bị.

## Nguồn và kiểm tra

- [SOURCES.md](SOURCES.md) liệt kê bộ model và tác giả. Có 1.824 GLB được nguồn ghi CC0 1.0, gồm 1.428 của Kenney, 329 của Quaternius và 67 của Pichuliru. Xem [điều khoản CC0](CC0-1.0.txt).
- 13 GLB trong các thư mục Red_Mesa được dựng riêng cho dự án. [Mã Blender](source/red_mesa_gear.py) dùng Blender 5.2.5. Chỉ chạy bằng phiên Blender mới vì script xóa đối tượng trong scene đang mở và ghi lại 13 GLB.
- [catalog.json](catalog.json) lưu đường dẫn tương đối, nguồn, tác giả, giấy phép, số tam giác, clip, số byte và SHA-256 của từng file. Trường embedded đánh dấu 768 file đã được nhúng thêm PNG ngoài. Các GLB còn lại vốn đã độc lập.
- Đã thử nạp bằng GLTFDocument trong Godot 4.7.2 ở chế độ headless và tìm mesh trong từng scene. Để kiểm tra lại từ thư mục gốc dự án, dùng `godot --headless --script res://asset_library/source/verify.gd` với tệp thực thi Godot tương ứng. Việc thử nạp không đo hiệu năng bản đồ hay kiểm tra khả năng cầm nắm của nhân vật.
