<div align="center">

<img src="assets/images/app_icon.png" alt="Biểu tượng Giản Ký" width="112"/>

# Giản Ký (MoneJour)

**Ghi thu chi và nhật ký cảm xúc trong một ứng dụng Android, chạy 100% offline, dữ liệu chỉ nằm trên máy bạn.**

![Platform](https://img.shields.io/badge/platform-Android-3DDC84?logo=android&logoColor=white)
![Version](https://img.shields.io/badge/version-1.0.0-3b82f6)
![Flutter](https://img.shields.io/badge/Flutter-3.19%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.3%2B-0175C2?logo=dart&logoColor=white)
![Isar](https://img.shields.io/badge/database-Isar-7B61FF)
![Offline](https://img.shields.io/badge/offline-100%25-success)

[Tính năng](#-tính-năng) · [Ảnh chụp](#-ảnh-chụp) · [Cài đặt](#-cài-đặt) · [Sử dụng](#-sử-dụng) · [Phát triển](#-phát-triển) · [Kiến trúc](#-kiến-trúc) · [Định hướng](#-định-hướng)

<br/>

<img src="docs/screenshots/home.jpg" alt="Trang chủ: tổng tài sản, số dư từng ví, thu chi trong tháng, ô nhập nhanh" width="300"/>

</div>

---

## Giới thiệu

Phần lớn app quản lý chi tiêu bắt bạn tạo tài khoản và đẩy từng khoản tiêu lên máy chủ của họ. **Giản Ký** làm ngược lại: không tài khoản, không máy chủ, không quảng cáo hay theo dõi. Mọi khoản thu chi, ngân sách, khoản nợ và ghi chú đều nằm trong cơ sở dữ liệu trên điện thoại.

Ghi một khoản chi chỉ cần gõ một câu như `cafe 35k hôm qua`; app tự tách số tiền, ngày và đoán danh mục. Ghi chú hằng ngày có thể kèm tâm trạng, để bạn thấy mình tiêu nhiều hơn vào những ngày vui hay ngày buồn.

Xây dựng bằng **Flutter** với **Isar** làm cơ sở dữ liệu cục bộ. Cả phần đọc hóa đơn (ML Kit) cũng chạy ngay trên máy, không cần mạng.

## ✨ Tính năng

### Ghi chép
- **Nhập nhanh bằng một câu**: `lương 15tr ck`, `grab 52.000`... app nhận số tiền (`k`, `tr`, dấu chấm), ngày (`hôm qua`...), ví và gợi ý danh mục dựa trên những gì bạn từng ghi.
- **Đọc hóa đơn**: chụp hoặc chọn ảnh hóa đơn, nhận dạng chữ trên máy để điền số tiền; ảnh được lưu kèm giao dịch.
- **Khoản chi cố định**: tạo mẫu (tiền trọ, Netflix...) có lịch lặp lại, nhắc khi đến hạn và thanh toán bằng một chạm.
- **Widget màn hình chính**: xem số đã chi hôm nay, nút **+** để ghi nhanh.

### Quản lý tiền
| Mục | Mô tả |
|---|---|
| Ví | Nhiều ví (tiền mặt, ngân hàng...), chuyển tiền giữa các ví không tính vào chi tiêu |
| Danh mục | Danh mục thu / chi tuỳ chỉnh |
| Ngân sách | Hạn mức chi theo danh mục, cảnh báo khi sắp vượt |
| Mục tiêu tiết kiệm | Đặt số tiền mục tiêu và theo dõi tiến độ |
| Nợ / cho vay | Theo dõi khoản nợ và khoản cho vay |

### Thống kê & báo cáo
- Biểu đồ chi tiêu theo danh mục và theo thời gian.
- Báo cáo so với tháng trước, xu hướng 12 tháng, xu hướng của từng danh mục và tổng kết năm.

### Nhật ký
- Ghi chú hằng ngày kèm tâm trạng từ 1 (rất tệ) đến 5 (rất vui).
- Đối chiếu tâm trạng với chi tiêu.

### Bảo mật & dữ liệu
- Khoá app bằng **mã PIN** hoặc **vân tay / Face ID**, có **câu hỏi bảo mật** khi quên PIN.
- **Xuất / nhập** gói `.zip` (CSV + ảnh hóa đơn) để chuyển máy hoặc mở bằng Excel.
- **Sao lưu tự động** trước mỗi lần khôi phục / nhập file, có màn hình để khôi phục lại.
- **Sao lưu Google Drive** (tuỳ chọn) vào thư mục dữ liệu ẩn trong Drive của chính bạn.
- Giao diện Material 3, sáng / tối.

## 🖼 Ảnh chụp

<table>
  <tr>
    <td align="center" width="33%">
      <img src="docs/screenshots/add-transaction.jpg" alt="Màn hình thêm giao dịch"/>
      <br/><sub><b>Thêm giao dịch</b>: chi tiêu, thu nhập, chuyển tiền; đính kèm ảnh hóa đơn</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/stats.jpg" alt="Biểu đồ tròn chi tiêu theo danh mục"/>
      <br/><sub><b>Thống kê</b>: tỷ lệ chi tiêu theo danh mục</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/reports.jpg" alt="Báo cáo so với tháng trước và xu hướng 12 tháng"/>
      <br/><sub><b>Báo cáo</b>: so với tháng trước, xu hướng 12 tháng</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src="docs/screenshots/journal.jpg" alt="Danh sách ghi chú kèm tâm trạng"/>
      <br/><sub><b>Ghi chú</b>: tâm trạng mỗi ngày đối chiếu với chi tiêu</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/transactions.jpg" alt="Danh sách giao dịch gần đây"/>
      <br/><sub><b>Chi tiêu</b>: giao dịch theo ngày, có bộ lọc</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/settings.jpg" alt="Màn hình cài đặt"/>
      <br/><sub><b>Cài đặt</b>: Google Drive, ví, danh mục, khoá app</sub>
    </td>
  </tr>
</table>

<sub>Ảnh chụp trên máy ảo Android với dữ liệu mẫu.</sub>

## 📦 Cài đặt

**Yêu cầu:** điện thoại Android. Hiện chưa có bản cho iPhone.

1. Lấy file APK `app-arm64-v8a-release.apk` (dùng cho gần như mọi điện thoại từ 2017 trở lại đây; máy rất cũ dùng `app-armeabi-v7a-release.apk`).
2. Mở file, cho phép cài từ nguồn này, rồi bấm **Cài đặt**.

> [!NOTE]
> Ứng dụng chưa có trên Play Store nên Play Protect có thể báo *ứng dụng chưa được xác minh*. Chọn **Thêm chi tiết → Vẫn cài đặt** để tiếp tục.

> [!WARNING]
> Trước khi cài bản mới đè lên, hãy **xuất dữ liệu** trong **Cài đặt**. Nếu máy báo "Xung đột gói", bạn phải gỡ bản cũ, và gỡ app sẽ xoá dữ liệu.

Hướng dẫn chi tiết từng bước: [docs/misc/huong_dan_cai_dat_android.md](docs/misc/huong_dan_cai_dat_android.md).

## 🚀 Sử dụng

Ứng dụng có 4 tab: **Trang chủ**, **Chi tiêu**, **Ghi chú**, **Cài đặt**.

| Thao tác | Cách làm |
|---|---|
| Ghi nhanh một khoản | Gõ vào ô nhập nhanh ở **Trang chủ**, ví dụ `cafe 35k` |
| Ghi từ màn hình chính | Thêm widget **Giản Ký**, bấm **+** |
| Thanh toán khoản cố định | **Trang chủ** → mục khoản sắp đến hạn → xác nhận |
| Xem thống kê, báo cáo | Tab **Chi tiêu** → **Thống kê** → **Báo cáo** |
| Ghi nhật ký kèm tâm trạng | Tab **Ghi chú** |
| Đặt mã PIN, vân tay | **Cài đặt → Bảo mật** |
| Xuất / nhập / sao lưu Drive | **Cài đặt** |

Dữ liệu (cơ sở dữ liệu Isar và ảnh hóa đơn) nằm trong thư mục riêng của app trên điện thoại. Gỡ app là mất dữ liệu, nên hãy xuất file hoặc sao lưu Drive định kỳ.

## 🛠 Phát triển

### Yêu cầu
- [Flutter SDK](https://docs.flutter.dev/get-started/install) 3.19+ (Dart 3.3+)
- Android SDK, cùng một điện thoại thật hoặc máy ảo Android

### Chạy

```bash
git clone https://github.com/TranCongAnh-01A/Quan-ly-tai-chinh-offline.git
cd Quan-ly-tai-chinh-offline
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # sinh code cho model Isar (bắt buộc)
flutter run
```

Tính năng sao lưu Google Drive cần cấu hình OAuth riêng: xem [docs/google_drive_api_setup.md](docs/google_drive_api_setup.md).

### Kiểm tra

```bash
flutter analyze      # phân tích tĩnh
flutter test         # unit test + widget test
```

### Build bản phát hành

| Mục đích | Lệnh | Dung lượng |
|---|---|---|
| Đăng Play Store | `flutter build appbundle --release` | Play Store chỉ gửi phần hợp với từng máy |
| Gửi APK cài trực tiếp | `flutter build apk --release --split-per-abi` | ~36 MB (arm64), ~30 MB (armv7) |
| Một APK cho mọi máy | `flutter build apk --release` | ~95 MB, nên tránh |

File APK nằm trong `build/app/outputs/flutter-apk/`.

Mặc định bản release được ký bằng **debug key** (không đăng Play Store được). Để ký bằng khóa thật, tạo `android/key.properties` (đã có trong `.gitignore`, **không commit**):

```properties
storePassword=<mật_khẩu_keystore>
keyPassword=<mật_khẩu_key>
keyAlias=<tên_alias>
storeFile=<đường_dẫn_tới_file_.jks>
```

<details>
<summary><b>Vì sao APK nặng như vậy?</b></summary>

Mỗi kiến trúc CPU gồm Flutter engine (~11 MB), code Dart của app (~9 MB) và ML Kit đọc hóa đơn (~10,5 MB). APK universal gói cả ba kiến trúc nên nặng gần gấp ba.

ML Kit được cố ý đóng gói sẵn thay vì dùng bản qua Google Play Services (nhẹ hơn ~10 MB), vì bản đó phải tải model qua mạng ở lần dùng đầu và cần máy có Play Services, trái với nguyên tắc chạy offline của app.

</details>

## 🧱 Kiến trúc

```mermaid
flowchart LR
    UI["UI Flutter<br/>(màn hình, widget)"] <--> Cubit["Cubit<br/>(flutter_bloc)"]
    Cubit --> Repo["Repository"]
    Repo --> DB[("Isar<br/>trên máy")]
    Cubit --> Svc["Services"]
    Svc --> OCR["ML Kit<br/>đọc hóa đơn"]
    Svc --> Files["Xuất / nhập .zip<br/>sao lưu tự động"]
    Svc --> Drive["Google Drive<br/>(tuỳ chọn)"]
    Svc --> OS["Thông báo, widget,<br/>secure storage"]
```

| Tầng | Công nghệ |
|---|---|
| Giao diện | Flutter, Material 3, `fl_chart`, `google_fonts`, Phosphor Icons, Lottie |
| Trạng thái | `flutter_bloc` (Cubit), `equatable` |
| Dữ liệu | Isar Community, `shared_preferences`, `flutter_secure_storage` |
| Thiết bị | `local_auth`, `google_mlkit_text_recognition`, `image_picker`, `flutter_local_notifications`, `home_widget` |
| Sao lưu | `archive`, `csv`, `file_picker`, `share_plus`, Google Drive API, Google Sign-In |
| Kiểm thử | `flutter_test`, `mocktail` |

### Cấu trúc thư mục

```
├── lib/
│   ├── core/          # Hằng số, theme, tiện ích (nhập nhanh, tâm trạng, định dạng tiền...)
│   ├── data/
│   │   ├── models/        # Model Isar: expense, wallet, budget, debt, journal...
│   │   └── repositories/  # Truy cập dữ liệu
│   ├── logic/         # Cubit theo nghiệp vụ: expense, budget, debt, journal, wallet, stats...
│   ├── services/      # Database, Drive, xuất/nhập, OCR, nhắc nhở, widget, lưu trữ an toàn
│   └── ui/            # Màn hình, widget dùng chung, điều hướng
├── test/              # Unit test và widget test
├── android/ · ios/ · windows/
└── docs/              # Tài liệu dự án
```

Tài liệu sâu hơn: [kiến trúc & logic](docs/mone_jour_architecture_and_logic.md) · [thiết lập chi tiết](docs/mone_jour_setup.md) · [cẩm nang cho người mới](docs/ONBOARDING.md) · [bản đồ tài liệu](docs/INDEX.md).

## 🗺 Định hướng

- [ ] Phát hành APK qua GitHub Releases
- [ ] Đăng lên Google Play Store
- [ ] Hỗ trợ iPhone (iOS)

## 👤 Tác giả

[@TranCongAnh-01A](https://github.com/TranCongAnh-01A)

Nếu thấy dự án hữu ích, hãy cho một ⭐ để ủng hộ nhé!
