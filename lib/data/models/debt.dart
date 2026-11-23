import 'package:isar_community/isar.dart';

part 'debt.g.dart';

/// Một khoản vay hoặc cho vay với 1 người.
///
/// Tiền thật di chuyển được ghi bằng Expense có `isDebt = true` và
/// `debtId` trỏ về đây: lúc đưa/nhận tiền vay (tùy chọn) và mỗi lần trả.
/// Các dòng này đổi số dư ví nhưng không tính là thu nhập/chi tiêu.
@collection
class Debt {
  Id id = Isar.autoIncrement;

  /// Tên người vay / người cho mình vay.
  late String personName;

  /// true: mình CHO VAY (người ta nợ mình).
  /// false: mình ĐI VAY (mình nợ người ta).
  late bool isLending;

  /// Số tiền gốc.
  late double amount;

  String? note;

  /// Ngày phát sinh khoản vay.
  late DateTime date;

  /// Hạn trả (tùy chọn).
  DateTime? dueDate;

  late DateTime createdAt;
}
