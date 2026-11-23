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

## Nếu bạn tự build từ source

Mỗi máy tính có một **debug key** riêng để ký APK (file `C:\Users\<tên>\.android\debug.keystore`).
Bạn tự build thì APK mang chữ ký khác với APK trong nhóm. Hệ quả:

- **Không cài đè chéo được.** Trên cùng 1 điện thoại, đang dùng bản người A build mà cài bản người B build
  (hoặc ngược lại) sẽ báo **"Xung đột gói"**, phải gỡ app, và gỡ app là mất dữ liệu.
  Ai chỉ cài bản do chính mình build lên máy mình thì không sao.
- **Sao lưu Google Drive báo lỗi 10.** Đăng nhập Google gắn với mã SHA-1 của khóa ký trong project Google Cloud
  của app. Khóa khác thì đăng nhập bị từ chối. Các tính năng khác chạy offline nên không ảnh hưởng.

Chọn 1 trong 3 cách:

1. **Một người build, gửi APK cho cả nhóm** (cách đang dùng). Không phải làm gì thêm.
2. **Mỗi người tự build, tự cài cho máy mình** (xem mục ngay dưới).
3. **Nhiều người cùng build cho cả nhóm: dùng chung 1 file khóa.**
   - Người build chính gửi riêng file `debug.keystore` của mình qua tin nhắn riêng. **Không đưa lên git.**
   - Người nhận sao lưu file `debug.keystore` cũ của mình, rồi chép file nhận được đè vào
     `C:\Users\<tên>\.android\debug.keystore`.
   - Khi đó APK của mọi người có cùng chữ ký: cài đè chéo được và đăng nhập Drive chạy luôn.

### Mỗi người tự build cho mình

Mỗi người lấy source, tự build APK trên máy mình và chỉ cài lên điện thoại của mình. Cách này **gần như
không có vấn đề gì**:

- **Cài và cập nhật bình thường.** Chữ ký chỉ cần khớp giữa bản cũ và bản mới trên cùng 1 điện thoại. Luôn
  build trên cùng 1 máy tính thì luôn cùng chữ ký, cài đè bao nhiêu lần dữ liệu vẫn còn.
- **Dữ liệu mỗi người vẫn riêng**, nằm trên điện thoại của người đó.
- **Chuyển dữ liệu giữa các bản vẫn được.** File xuất ra (**Cài đặt → Quản lý dữ liệu → Xuất dữ liệu**) không
  phụ thuộc chữ ký, bản do ai build cũng nhập được.

Chỉ cần lưu ý 2 việc:

1. **Sao lưu Google Drive sẽ báo lỗi 10** cho tới khi SHA-1 của máy bạn được khai báo: gửi SHA-1 (lệnh ở dưới)
   cho chủ project Google Cloud để thêm vào OAuth client (thêm nhiều mã được), hoặc tự tạo project riêng.
   Không dùng Drive thì bỏ qua.
2. **Tự sao lưu file `debug.keystore` của mình.** Cài lại Windows hay đổi máy mà mất file này thì bản build
   sau không cài đè được nữa. Khi đó: xuất dữ liệu ra file → gỡ app → cài bản mới → nhập lại.

### Lấy mã SHA-1 cho Google Drive

Nếu không muốn dùng chung khóa mà vẫn cần sao lưu Drive: lấy SHA-1 của máy mình bằng lệnh dưới, rồi nhờ
chủ project Google Cloud thêm vào OAuth client Android (hoặc tự tạo project riêng theo
[google_drive_api_setup.md](../google_drive_api_setup.md)). `keytool` nằm trong thư mục
`jbr\bin` của Android Studio nếu máy báo không tìm thấy lệnh.

```powershell
keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```

> Người build chính nên **sao lưu file `debug.keystore`** ra chỗ an toàn. Cài lại Windows hay đổi máy mà mất
> file này thì bản build sau sẽ ký khác, cả nhóm phải gỡ app cài lại.

## Nên biết

- Dữ liệu chỉ nằm trên máy bạn, app không gửi đi đâu trừ khi bạn tự bật sao lưu Google Drive.
- Đọc hóa đơn bằng ảnh cũng chạy ngay trên máy, không cần mạng.
- Thấy lỗi thì chụp màn hình và gửi vào nhóm, kèm tên máy và bản Android.

---

*Bản thử nghiệm nội bộ, cài ngoài Play Store. Cách build ra các file APK trên: xem mục "Build bản phát hành" trong [README](../../README.md).*
