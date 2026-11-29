<div align="center">

<img src="assets/images/app_icon.png" alt="Giản Ký" width="112" />

# Giản Ký (MoneJour)

**Quản lý chi tiêu cá nhân và nhật ký trong một ứng dụng, chạy 100% offline.**

[![Flutter](https://img.shields.io/badge/Flutter-%E2%89%A53.19-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-%E2%89%A53.3-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/platform-Android-3DDC84?logo=android&logoColor=white)](docs/misc/huong_dan_cai_dat_android.md)
[![Offline-first](https://img.shields.io/badge/offline-first-success)](#-quyền-riêng-tư)

[Tính năng](#-tính-năng) · [Cài đặt](#-cài-đặt-cho-người-dùng) · [Phát triển](#-bắt-đầu-phát-triển) · [Kiến trúc](#-kiến-trúc) · [Tài liệu](#-tài-liệu) · [Đóng góp](#-đóng-góp)

</div>

---

## Giới thiệu

Giản Ký giúp bạn ghi lại tiền vào, tiền ra và cả những gì đã xảy ra trong ngày, ngay trên điện thoại.
Dữ liệu nằm trên máy của bạn: ứng dụng không cần tài khoản, không có máy chủ riêng và không gửi dữ liệu đi đâu.
Sao lưu lên Google Drive là tùy chọn, và bản sao lưu nằm trong Drive của chính bạn.

## ✨ Tính năng

| Nhóm | Chi tiết |
|---|---|
| **Thu chi** | Ghi khoản thu/chi theo danh mục và ví, khoản chi cố định có nhắc hạn, ghi nhanh từ widget màn hình chính |
| **Ngân sách & mục tiêu** | Hạn mức chi theo danh mục, mục tiêu tiết kiệm, theo dõi khoản nợ / cho vay |
| **Đọc hóa đơn** | Chụp hóa đơn, nhận dạng chữ bằng ML Kit chạy ngay trên máy, không cần mạng |
| **Thống kê** | Biểu đồ và báo cáo theo thời gian, danh mục, ví |
| **Nhật ký** | Trình soạn thảo ghi chú cảm xúc và sự kiện mỗi ngày |
| **Bảo mật** | Khóa bằng mã PIN, vân tay / Face ID, câu hỏi bảo mật khi quên PIN |
| **Sao lưu** | Xuất/nhập gói `.zip` (CSV + ảnh hóa đơn), sao lưu và khôi phục qua Google Drive |
| **Giao diện** | Material 3, chế độ sáng / tối |

## 🔒 Quyền riêng tư

- Toàn bộ dữ liệu lưu cục bộ trong cơ sở dữ liệu [Isar](https://isar.dev); thông tin nhạy cảm dùng `flutter_secure_storage`.
- Không có analytics, quảng cáo hay máy chủ trung gian.
- Mô hình ML Kit được đóng gói sẵn trong app (không tải qua Google Play Services), nên tính năng đọc hóa đơn chạy được khi không có mạng.
- Google Drive chỉ được dùng khi bạn tự bật; app lưu bản sao lưu vào thư mục dữ liệu ẩn của ứng dụng trong Drive của bạn.

## 📲 Cài đặt cho người dùng

Ứng dụng chưa có trên Play Store. Hiện chỉ hỗ trợ **Android**, cài bằng file APK:

1. Tải `app-arm64-v8a-release.apk` (dùng cho hầu hết điện thoại từ 2017 trở lại đây).
2. Mở file, cho phép cài từ nguồn này, rồi bấm **Cài đặt**.

Hướng dẫn đầy đủ (chọn đúng file, cảnh báo Play Protect, sao lưu trước khi cập nhật): [huong_dan_cai_dat_android.md](docs/misc/huong_dan_cai_dat_android.md).

## 🚀 Bắt đầu phát triển

**Yêu cầu:** Flutter SDK ≥ 3.19, Dart ≥ 3.3, Android SDK (hoặc máy ảo Android).

```bash
git clone https://github.com/TranCongAnh-01A/Quan-ly-tai-chinh-offline.git
cd Quan-ly-tai-chinh-offline

flutter pub get
dart run build_runner build --delete-conflicting-outputs   # sinh code cho model Isar (bắt buộc)
flutter run
```

Chạy kiểm thử:

```bash
flutter test
```

Tính năng sao lưu Google Drive cần cấu hình OAuth riêng, xem [google_drive_api_setup.md](docs/google_drive_api_setup.md).

## 📦 Build bản phát hành

| Mục đích | Lệnh | Dung lượng |
|---|---|---|
| Đăng Play Store | `flutter build appbundle --release` | Play Store chỉ gửi phần hợp với từng máy |
| Gửi APK cài trực tiếp | `flutter build apk --release --split-per-abi` | ~36 MB (arm64), ~30 MB (armv7) |
| Một APK cho mọi máy | `flutter build apk --release` | ~95 MB, nên tránh |

<details>
<summary><b>Ký bản release bằng khóa thật</b></summary>

Mặc định bản release được ký bằng **debug key** để `flutter run --release` chạy được ngay; bản này không đăng lên Play Store được.

Tạo file `android/key.properties` (đã có trong `.gitignore`, **không commit**):

```properties
storePassword=<mật_khẩu_keystore>
keyPassword=<mật_khẩu_key>
keyAlias=<tên_alias>
storeFile=<đường_dẫn_tới_file_.jks>
```

Khi có file này, các lệnh build release sẽ tự ký bằng khóa thật.

</details>

<details>
<summary><b>Vì sao APK nặng như vậy?</b></summary>

Mỗi kiến trúc CPU gồm Flutter engine (~11 MB), code Dart của app (~9 MB) và ML Kit đọc hóa đơn (~10,5 MB).
APK universal gói cả ba kiến trúc nên nặng gần gấp ba; với `--split-per-abi`, điện thoại hiện nay dùng file `arm64-v8a`, máy rất cũ dùng `armeabi-v7a`, còn `x86_64` chỉ dành cho máy ảo.

ML Kit được cố ý đóng gói sẵn thay vì dùng bản qua Google Play Services (nhẹ hơn ~10 MB), vì bản đó phải tải model qua mạng ở lần dùng đầu và cần máy có Play Services, trái với nguyên tắc chạy offline của app.

</details>

## 🏗 Kiến trúc

| Thành phần | Công nghệ |
|---|---|
| Framework | Flutter (Dart), Material 3 |
| Cơ sở dữ liệu | Isar Community (NoSQL, cục bộ) |
| Quản lý trạng thái | `flutter_bloc` (Cubit) |
| Biểu đồ | `fl_chart` |
| Nhận dạng hóa đơn | `google_mlkit_text_recognition` (on-device) |
| Bảo mật | `local_auth`, `flutter_secure_storage` |
| Đồng bộ | Google Drive API, Google Sign-In |
| Nhắc nhở & widget | `flutter_local_notifications`, `home_widget` |

```
lib/
├── core/       # hằng số, theme, tiện ích dùng chung
├── data/       # model Isar và repository
├── logic/      # Cubit theo từng nghiệp vụ (expense, budget, debt, journal, wallet, ...)
├── services/   # database, sao lưu Drive, xuất/nhập, OCR, nhắc nhở, widget, lưu trữ an toàn
└── ui/         # màn hình, widget, điều hướng
test/           # unit test và widget test
```

Chi tiết luồng dữ liệu và quy tắc nghiệp vụ: [mone_jour_architecture_and_logic.md](docs/mone_jour_architecture_and_logic.md).

## 📚 Tài liệu

| Tài liệu | Nội dung |
|---|---|
| [INDEX](docs/INDEX.md) | Bản đồ toàn bộ tài liệu |
| [ONBOARDING](docs/ONBOARDING.md) | Cẩm nang cho người mới và quy trình đóng góp |
| [Thiết lập chi tiết](docs/mone_jour_setup.md) | Cài môi trường và cấu hình nâng cao |
| [Google Drive API](docs/google_drive_api_setup.md) | Bật tính năng sao lưu đám mây |
| [Cài trên Android](docs/misc/huong_dan_cai_dat_android.md) | Hướng dẫn cho người dùng cuối |

## 🤝 Đóng góp

Mọi báo lỗi, đề xuất và pull request đều được hoan nghênh.

1. Đọc [ONBOARDING](docs/ONBOARDING.md) trước khi bắt đầu.
2. Tạo nhánh mới từ `main` (ví dụ `feat/ten-tinh-nang`, `fix/mo-ta-loi`).
3. Đặt tên commit theo [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `docs:`, ...).
4. Chạy `flutter analyze` và `flutter test` trước khi mở pull request.

Báo lỗi tại [Issues](https://github.com/TranCongAnh-01A/Quan-ly-tai-chinh-offline/issues), kèm phiên bản app, đời máy và các bước tái hiện.
