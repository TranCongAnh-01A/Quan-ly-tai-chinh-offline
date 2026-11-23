import 'package:isar_community/isar.dart';

part 'expense.g.dart';

/// Nguồn tiền để chi tiêu
enum FundingSource {
  cash, // Tiền mặt
  bank, // Tài khoản / Thẻ
}

/// Bảng chi tiêu — lưu trữ mỗi giao dịch thu/chi.
///
/// Tại sao dùng Isar Collection thay SQLite Table:
///   - Type-safe: compiler bắt lỗi thay vì runtime crash
///   - Zero-boilerplate: không cần viết SQL migration
///   - Index tự động: full-text search + composite index
@collection
class Expense {
  Id id = Isar.autoIncrement;

  /// Số tiền (VND). Dương = chi tiêu, âm = thu nhập.
  late double amount;

  /// Mã danh mục (ăn uống, di chuyển, mua sắm...)
  @Index()
  late String category;

  /// Ghi chú ngắn cho giao dịch
  String? note;

  /// Ngày giao dịch (không bao gồm giờ)
  /// Composite index [date, isIncome] tối ưu query getTotalExpense/Income
  @Index(composite: [CompositeIndex('isIncome')])
  late DateTime date;

  /// Đánh dấu đây là khoản thu nhập (true) hay chi tiêu (false)
  late bool isIncome;

  /// Thời điểm tạo record
  late DateTime createdAt;

  /// Đánh dấu đây có phải là giao dịch sinh ra từ chi tiêu cố định không
  bool isFixed = false;

  /// Đánh dấu đây có phải là giao dịch chuyển tiền nội bộ không
  bool isTransfer = false;

  /// Nguồn tiền đời cũ, trước khi có nhiều ví. Chỉ còn dùng để suy ra ví
  /// cho giao dịch cũ chưa có [walletKey] — xem [ExpenseWallet].
  @enumerated
  FundingSource source = FundingSource.cash;

  /// Ví mà giao dịch rút tiền ra / nạp tiền vào. Với chuyển tiền: ví nguồn.
  /// Null với giao dịch tạo trước khi có tính năng ví.
  String? walletKey;

  /// Chuyển tiền: ví đích.
  String? toWalletKey;

  /// Dòng tiền vay/cho vay/trả nợ: làm đổi số dư ví nhưng KHÔNG phải thu
  /// nhập hay chi tiêu, nên bị loại khỏi thống kê và hạn mức giống chuyển tiền.
  bool isDebt = false;

  /// Khoản vay/nợ mà dòng tiền này thuộc về.
  @Index()
  int? debtId;

  /// Đường dẫn lưu ảnh hóa đơn (tùy chọn)
  String? receiptImagePath;
}

/// Mã 2 ví mặc định — trùng với FundingSource cũ.
const String cashWalletKey = 'cash';
const String bankWalletKey = 'bank';

/// Giải ví thật của giao dịch, kể cả giao dịch cũ chưa có [Expense.walletKey].
///
/// Không migrate dữ liệu cũ mà suy ra lúc đọc: backup đời cũ khôi phục vào
/// vẫn đúng mà không cần bước chuyển đổi nào.
extension ExpenseWallet on Expense {
  String get _legacyKey =>
      source == FundingSource.cash ? cashWalletKey : bankWalletKey;

  String get effectiveWalletKey => walletKey ?? _legacyKey;

  /// Ví đích của chuyển tiền (null nếu không phải chuyển tiền).
  String? get effectiveToWalletKey {
    if (!isTransfer) return null;
    if (toWalletKey != null) return toWalletKey;
    // Đời cũ chỉ có 2 quỹ: chuyển từ quỹ này thì đích là quỹ kia
    return source == FundingSource.cash ? bankWalletKey : cashWalletKey;
  }

  /// Có tính vào thu/chi (thống kê, hạn mức, tổng thu chi tháng) không.
  bool get countsAsIncomeOrExpense => !isTransfer && !isDebt;
}
