# 📋 PROJECT_CONTEXT — MoneJour (Giản Ký)

> **Cập nhật lần cuối:** 2026-08-03
> **Phiên bản:** 1.0.0+1
> **Trạng thái:** MVP hoàn thiện — Sẵn sàng production (Đã bổ sung tài liệu thiết lập và chạy dự án cho lập trình viên mới)

---

## 1. Tổng Quan Dự Án

**MoneJour (Giản Ký)** là ứng dụng **quản lý chi tiêu cá nhân + ghi chú nhật ký** dành cho người Việt, xây dựng bằng Flutter theo kiến trúc **Offline-first** (100% hoạt động không cần internet).

### Đặc điểm cốt lõi

- 🔒 **Offline-first**: Mọi dữ liệu lưu local bằng Isar NoSQL Database
- 📊 **Quản lý chi tiêu**: Thu/Chi, Ngân sách theo danh mục, Chi tiêu cố định (template)
- 📝 **Nhật ký cá nhân**: Ghi chú tự do
- ☁️ **Cloud Sync tùy chọn**: Backup/Restore qua Google Drive (appDataFolder)
- 🔐 **Bảo mật**: PIN code + Biometric + Câu hỏi bảo mật
- 🌙 **Dark Mode**: Hỗ trợ Light/Dark theme
- 🇻🇳 **Tiếng Việt**: Locale vi_VN, format tiền VND

---

## 2. Tech Stack

| Tầng | Công nghệ | Phiên bản |
| ------ | ----------- | ----------- |
| **Framework** | Flutter | ≥3.19.0 |
| **Ngôn ngữ** | Dart | ≥3.3.0 <4.0.0 |
| **Database** | Isar (NoSQL) | ^3.1.0+1 |
| **State Management** | flutter_bloc (Cubit) | ^9.0.0 |
| **Charts** | fl_chart | ^0.69.0 |
| **Cloud Sync** | Google Drive API (googleapis) | ^16.0.0 |
| **Auth** | google_sign_in | ^6.2.2 |
| **Export** | archive (ZIP), share_plus | ^4.0.9, ^10.0.0 |
| **Import** | file_picker | ^8.1.4 |
| **Biometric** | local_auth | ^3.0.1 |
| **Animation** | lottie | ^3.3.3 |
| **Locale** | intl, flutter_localizations | ^0.20.2 |
| **Preferences** | shared_preferences | ^2.5.5 |

---

## 3. Kiến Trúc Hệ Thống

```
lib/
├── main.dart                          # Entry point — khởi tạo DB, locale, BlocProviders
├── core/
│   ├── constants/
│   │   └── categories.dart            # Danh mục mặc định, bộ icon/màu, CategoryRegistry
│   ├── theme/
│   │   └── app_theme.dart             # Material 3 theme (Light/Dark) — Palette Blue Pastel
│   └── utils/
│       ├── currency_formatter.dart    # formatVND() — 1500000 → "1.500.000 ₫"
│       ├── currency_input_formatter.dart # TextInputFormatter auto format hàng nghìn
│       ├── date_formatter.dart        # Format ngày kiểu VN
│       └── expense_grouper.dart       # Gom nhóm giao dịch theo ngày
├── data/
│   ├── models/                        # Isar @collection
│   │   ├── expense.dart               # Giao dịch thu/chi (7 fields)
│   │   ├── budget.dart                # Hạn mức theo danh mục/tháng
│   │   ├── fixed_expense.dart         # Template chi tiêu cố định
│   │   └── journal.dart               # Ghi chú cá nhân
│   └── repositories/                  # Repository pattern — tách DB logic
│       ├── expense_repository.dart    # CRUD + query + thống kê
│       ├── budget_repository.dart     # Upsert + query theo tháng
│       ├── fixed_expense_repository.dart # CRUD + execute (clone → Expense)
│       └── journal_repository.dart    # CRUD cơ bản
├── logic/                             # Cubit (State Management)
│   ├── expense/                       # ExpenseCubit + ExpenseState (sealed class)
│   ├── budget/                        # BudgetCubit + BudgetState + BudgetProgress
│   ├── fixed_expense/                 # FixedExpenseCubit + FixedExpenseState
│   ├── journal/                       # JournalCubit + JournalState
│   ├── stats/                         # StatsCubit + StatsState (Month/Year/Custom)
│   ├── theme/                         # ThemeCubit (Light/Dark toggle)
│   ├── settings/                      # SettingsCubit + SettingsState (PIN, Biometric)
│   └── cloud_sync/                    # CloudSyncCubit (Google Drive backup/restore)
├── services/
│   ├── database_service.dart          # Singleton Isar instance
│   ├── cloud_sync_service.dart        # Google Sign-In + Drive API wrapper
│   ├── export_service.dart            # Export JSON + CSV ZIP
│   └── import_service.dart            # Import JSON + CSV ZIP
└── ui/
    ├── navigation/
    │   └── app_navigation.dart        # Bottom Nav (4 tab) + Tutorial dialog
    ├── screens/
    │   ├── splash/splash_screen.dart  # Lottie animation → AuthWrapper
    │   ├── auth/
    │   │   ├── auth_wrapper.dart       # Auto-lock khi app paused
    │   │   └── pin_screen.dart         # PIN verify/setup + Biometric + Câu hỏi bảo mật
    │   ├── home/
    │   │   ├── home_screen.dart        # Dashboard: Summary + Budget + Fixed Expense + Stats
    │   │   └── widgets/
    │   │       ├── budget_dialog.dart
    │   │       ├── fixed_expense_actions_sheet.dart
    │   │       └── template_sheet.dart
    │   ├── expense/
    │   │   ├── expense_list_screen.dart # Danh sách giao dịch + tìm kiếm/lọc
    │   │   └── add_expense_screen.dart  # Form thêm/sửa giao dịch
    │   ├── journal/
    │   │   ├── journal_screen.dart     # Danh sách ghi chú
    │   │   └── note_editor_screen.dart # Trình soạn thảo ghi chú
    │   ├── stats/stats_screen.dart     # Biểu đồ tròn/cột + lọc Tháng/Năm/Tùy chọn
    │   └── settings/settings_screen.dart # Cài đặt toàn diện
    └── widgets/                        # Shared widgets
        ├── animated_slide_down.dart
        ├── budget_progress_card.dart
        ├── category_picker.dart
        ├── expense_action_sheet.dart
        ├── filter_transaction_sheet.dart
        ├── fixed_expense_card.dart
        ├── grouped_transaction_list.dart
        ├── summary_card.dart
        └── tutorial_dialog.dart
```

---

## 4. Luồng Dữ Liệu (Data Flow)

```mermaid
flowchart TD
    A[UI Screen] -->|User Action| B[Cubit]
    B -->|CRUD Operations| C[Repository]
    C -->|Read/Write| D[(Isar Database)]
    D -->|watchLazy Stream| C
    C -->|Auto Trigger| B
    B -->|emit State| A

    E[Cloud Sync] -->|Export JSON| F[Google Drive]
    F -->|Restore JSON| E
    E -->|Import/Export| D
```

**Pattern chung của các Cubit:**

1. **Constructor** → Subscribe vào `repository.watchChanges()` (Isar stream)
2. **User Action** → Gọi repository method → Isar ghi data
3. **Isar Watcher** → Tự động trigger `_reload()` → emit state mới
4. **UI** → `BlocBuilder` nhận state → rebuild tự động

---

## 4b. Ví, Khoản Cố Định, Vay Nợ, Mục Tiêu

**Ví (`Wallet`)** — thay cho cặp cố định Tiền mặt/Tài khoản. Hai ví mặc định có mã `cash`, `bank` (trùng `FundingSource` cũ). Giao dịch trỏ ví bằng `walletKey` / `toWalletKey` (chuyển tiền); giao dịch đời cũ chưa có `walletKey` được suy ra từ `source` lúc đọc (`ExpenseWallet.effectiveWalletKey`), không migrate. Số dư ví = số dư ban đầu + dòng tiền (`computeWalletBalances`). Ví đã có giao dịch chỉ đóng được, không xóa.

**Khoản cố định lặp hằng tháng** — `FixedExpense.dueDay` (1–31, tháng ngắn thì là ngày cuối tháng) và `lastHandledPeriod` (năm*100+tháng đã trả/bỏ qua). Tới hạn thì hiện ở khối "Chờ xác nhận" trên Trang chủ và gửi thông báo lúc 8:00 (`ReminderService`, flutter_local_notifications). **App không bao giờ tự trừ tiền**: chỉ khi người dùng bấm xác nhận mới tạo `Expense` (cùng transaction với việc đánh dấu kỳ). Bỏ lỡ nhiều kỳ thì xử lý từng kỳ, cũ nhất trước. Logic kỳ hạn nằm trong `Recurrence` (hàm thuần, có test).

**Vay / nợ (`Debt`)** — dòng tiền thật ghi bằng `Expense` có `isDebt = true`, `debtId`: đổi số dư ví nhưng **không** tính vào thu/chi, thống kê, hạn mức (`countsAsIncomeOrExpense`). Còn nợ = gốc − tổng dòng trả (dòng ngược chiều lúc phát sinh).

**Mục tiêu tiết kiệm (`SavingsGoal`)** — phong bì ảo: góp/rút (`GoalEntry` embedded) chỉ ghi tiến độ, không trừ tiền ví.

Backup JSON version 3 có thêm `wallets`, `debts`, `savingsGoals`; CSV zip thêm `wallets.csv`, `debts.csv`, `savings_goals.csv` và cột mới ở cuối `expenses.csv`, `fixed_expenses.csv`.

## 5. Danh Mục Thu Chi

Danh mục lưu trong Isar (collection `TransactionCategory`). Người dùng thêm, sửa tên/icon/màu, ẩn, sắp xếp và xóa danh mục ở **Cài đặt → Danh mục**, hoặc tạo nhanh bằng chip "Thêm" trong bộ chọn danh mục.

- Giao dịch/hạn mức/khoản cố định trỏ tới danh mục bằng `key` (string), nên dữ liệu cũ không cần migrate.
- Danh mục mặc định: sửa được, ẩn được (trừ `other`, `income`), **không xóa được**. App tự seed lại nếu thiếu khi mở app và sau khi khôi phục backup.
- Xóa danh mục tự tạo: giao dịch và khoản cố định chuyển về `other` (hoặc `income` nếu là danh mục thu), hạn mức của danh mục đó bị xóa.
- UI tra cứu đồng bộ bằng `getCategoryById()` (đọc `CategoryRegistry`); widget hiển thị danh mục gọi `context.watchCategories()` để vẽ lại khi danh mục đổi.
- Backup JSON (từ version 2) có mảng `categories`, CSV zip có `categories.csv`. Khôi phục backup cũ thiếu danh mục thì app tạo lại "Danh mục khôi phục N" cho mã mà giao dịch đang trỏ tới.

Danh mục mặc định:

| ID | Tên | Icon | Dùng cho |
| ---- | ----- | ------ | ---------- |
| `food` | Ăn uống | 🍽️ restaurant | Chi tiêu |
| `transport` | Di chuyển | 🚗 directions_car | Chi tiêu |
| `shopping` | Mua sắm | 🛍️ shopping_bag | Chi tiêu |
| `entertainment` | Giải trí | 🎬 movie | Chi tiêu |
| `bills` | Hóa đơn | 🧾 receipt_long | Chi tiêu |
| `health` | Sức khỏe | ❤️ favorite | Chi tiêu |
| `education` | Học tập | 🎓 school | Chi tiêu |
| `income` | Thu nhập | 💰 account_balance_wallet | Thu nhập |
| `other` | Khác | ⋯ more_horiz | Cả hai |

---

## 6. Tính Năng Chi Tiết & Trạng Thái

### ✅ Đã Hoàn Thiện (Production Ready)

| # | Module | Mô tả |
| --- | -------- | ------- |
| 1 | **Chi tiêu/Thu nhập** | Thêm/Sửa/Xóa giao dịch, phân loại theo danh mục (tự tạo được) |
| 2 | **Số dư lũy kế** | Tính balance = Dư đầu kỳ + Thu nhập - Chi tiêu |
| 3 | **Ngân sách (Budget)** | Set hạn mức theo danh mục/tháng, cảnh báo 80%/100% |
| 4 | **Chi tiêu cố định** | Template 1-chạm → clone thành giao dịch thật |
| 5 | **Nhật ký (Journal)** | CRUD ghi chú cá nhân |
| 6 | **Thống kê (Stats)** | Biểu đồ tròn/cột, lọc theo Tháng/Năm/Khoảng tùy chỉnh |
| 7 | **Export/Import** | JSON đơn file + CSV ZIP (4 file) |
| 8 | **Cloud Sync** | Google Drive appDataFolder — backup/restore JSON |
| 9 | **Bảo mật** | PIN 4 số + Biometric + Câu hỏi bảo mật + Auto-lock |
| 10 | **Theme** | Light/Dark mode toggle |
| 11 | **Splash** | Lottie animation (Cat Paw Loading) |
| 12 | **Tutorial** | Dialog hướng dẫn lần đầu mở app |
| 13 | **Tìm kiếm/Lọc** | Filter giao dịch theo note, amount range, category |

---

## 7. Đánh Giá Kiến Trúc

### 🟢 Điểm Mạnh

| Tiêu chí | Đánh giá |
| ---------- | ---------- |
| **Separation of Concerns** | Rõ ràng: Model → Repository → Cubit → UI |
| **Repository Pattern** | Tách biệt DB logic khỏi business logic |
| **Sealed Class cho State** | Type-safe, compiler bắt buộc xử lý tất cả cases |
| **Isar Watcher** | Auto-refresh UI khi data thay đổi, không cần manual emit |
| **Singleton DB** | Đảm bảo 1 kết nối Isar duy nhất |
| **Comment tiếng Việt** | Giải thích rõ "tại sao", không chỉ "cái gì" |
| **Error Handling** | Có try-catch ở hầu hết các cubit và service |
| **Dark Mode** | Dùng `_buildTheme()` chung, giảm duplicate |
| **Auth Wrapper** | Xử lý tốt lifecycle (pause/resume) + cờ pauseLock |
