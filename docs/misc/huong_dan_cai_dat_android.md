# Cài Giản Ký trên điện thoại (Android)

Giản Ký chưa có trên Play Store nên cài bằng file APK, mất khoảng 2 phút.
Hiện chỉ có bản Android, iPhone chưa cài được.

## Chọn đúng file

| File | Khi nào dùng | Dung lượng |
|---|---|---|
| `app-arm64-v8a-release.apk` | **Dùng file này nếu không chắc.** Gần như mọi điện thoại từ 2017 trở lại đây | ~36 MB |
| `app-armeabi-v7a-release.apk` | Chỉ khi file trên báo "không tương thích" (máy đời cũ) | ~30 MB |

Có thêm file `x86_64` thì bỏ qua, file đó chỉ dành cho máy ảo trên máy tính.

## Các bước cài

1. **Tải file APK về máy.** Mở file được gửi trong nhóm (Zalo, Drive, Messenger…) và tải xuống.
2. **Mở file vừa tải.** Bấm vào thông báo tải xong, hoặc vào app **Tệp / File của bạn** → **Tải xuống**.
3. **Cho phép cài từ nguồn này.** Lần đầu Android sẽ chặn và hỏi. Bấm **Cài đặt** → bật **Cho phép từ nguồn này** → quay lại.
   Chỉ cần bật cho đúng app bạn dùng để mở file (Zalo, Chrome, Tệp…).
4. **Bấm Cài đặt.** Nếu Play Protect báo *ứng dụng chưa được xác minh*: bấm **Thêm chi tiết** → **Vẫn cài đặt**.
   Cảnh báo này hiện với mọi app không tải từ Play Store.
5. **Mở app lần đầu.** Khi app xin quyền **thông báo**, chọn **Cho phép** để được nhắc khoản cố định đến hạn.
   Mã PIN không bắt buộc, cài sau trong **Cài đặt → Bảo mật** cũng được.
6. **Thêm widget (không bắt buộc).** Nhấn giữ chỗ trống trên màn hình chính → **Tiện ích / Widgets** → tìm **Giản Ký** → kéo ra.
   Widget hiện số đã chi hôm nay và có nút **+** để ghi nhanh.

## ⚠️ Trước khi cài bản mới đè lên: sao lưu dữ liệu

Thường thì cài đè bản mới vẫn giữ nguyên dữ liệu. Nhưng nếu máy báo **"Xung đột gói"**
hoặc **"Ứng dụng chưa được cài đặt"**, bạn sẽ phải gỡ app cũ, và **gỡ app là mất hết dữ liệu**.

Vì vậy trước mỗi lần cập nhật:

- Vào **Cài đặt → Quản lý dữ liệu → Xuất dữ liệu** và lưu file ra ngoài, **hoặc**
- Sao lưu lên Google Drive trong mục **Đám mây**.

Cài xong bản mới thì nhập lại.

## Gặp lỗi thì làm gì

| Máy báo | Cách xử lý |
|---|---|
| Ứng dụng không tương thích với thiết bị | Máy đời cũ: cài file `armeabi-v7a` thay cho `arm64-v8a`. |
| Xung đột gói / Ứng dụng chưa được cài đặt | Bản mới được ký khác bản cũ. Sao lưu dữ liệu (xem mục trên), gỡ app cũ rồi cài lại. |
| Không thấy nút cho phép cài | Vào **Cài đặt máy → Ứng dụng → Truy cập đặc biệt → Cài ứng dụng không rõ**, bật cho app đang dùng để mở file. |
| Không nhận được thông báo nhắc | **Cài đặt máy → Ứng dụng → Giản Ký → Thông báo** → bật. Khoản đến hạn vẫn luôn hiện ở Trang chủ trong app. |
| Không thấy Giản Ký trong danh sách widget | Mở app 1 lần sau khi cài rồi tìm lại. |

## Nên biết

- Dữ liệu chỉ nằm trên máy bạn, app không gửi đi đâu trừ khi bạn tự bật sao lưu Google Drive.
- Đọc hóa đơn bằng ảnh cũng chạy ngay trên máy, không cần mạng.
- Thấy lỗi thì chụp màn hình và gửi vào nhóm, kèm tên máy và bản Android.

---

*Bản thử nghiệm nội bộ, cài ngoài Play Store. Cách build ra các file APK trên: xem mục "Build bản phát hành" trong [README](../../README.md).*
