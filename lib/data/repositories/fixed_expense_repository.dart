import 'package:isar_community/isar.dart';

import '../../services/database_service.dart';
import '../models/expense.dart';
import '../models/fixed_expense.dart';

/// Repository cho chi tiêu cố định — CRUD template + execute thanh toán.
///
/// Tại sao tách repo riêng thay vì nhồi vào ExpenseRepository:
///   - FixedExpense và Expense là 2 collection khác nhau
///   - Mỗi repo chỉ chịu trách nhiệm 1 collection (Single Responsibility)
///   - executeFixedExpense() chạm cả 2 collection nhưng logic chính là
///     "chuyển template thành giao dịch" → thuộc về FixedExpenseRepo
class FixedExpenseRepository {
  Isar get _db => DatabaseService.instance;

  /// Thêm template chi tiêu cố định mới.
  Future<void> add(FixedExpense template) async {
    await _db.writeTxn(() => _db.fixedExpenses.put(template));
  }

  /// Cập nhật template.
  Future<void> update(FixedExpense template) async {
    await _db.writeTxn(() => _db.fixedExpenses.put(template));
  }

  /// Xóa template theo ID.
  Future<void> delete(int id) async {
    await _db.writeTxn(() => _db.fixedExpenses.delete(id));
  }

  /// Lấy tất cả template, sắp xếp theo thời gian tạo.
  Future<List<FixedExpense>> getAll() async {
    return _db.fixedExpenses.where().sortByCreatedAt().findAll();
  }

  /// Xác nhận đã thanh toán — tạo Expense thật từ template.
  ///
  /// Đây là cách DUY NHẤT để khoản cố định trừ tiền: app không bao giờ tự
  /// trừ khi tới hạn, chỉ nhắc rồi đợi người dùng xác nhận.
  ///
  /// [period]: kỳ đang trả (khoản lặp hằng tháng). Ghi nhận cùng transaction
  /// với giao dịch để không bao giờ có cảnh đã trừ tiền mà kỳ vẫn "chờ xác
  /// nhận" (hoặc ngược lại).
  /// [amount]: số tiền thực trả — hóa đơn điện nước mỗi tháng mỗi khác.
  Future<void> executeFixedExpense(
    FixedExpense template, {
    required String walletKey,
    int? period,
    double? amount,
    DateTime? date,
  }) async {
    final now = DateTime.now();
    final expense = Expense()
      ..amount = amount ?? template.amount
      ..category = template.categoryId
      ..date = date ?? now
      ..isIncome = false
      ..note = template.note ?? template.title
      ..createdAt = now
      ..isFixed = true
      ..walletKey = walletKey
      ..source =
          walletKey == cashWalletKey ? FundingSource.cash : FundingSource.bank;

    await _db.writeTxn(() async {
      await _db.expenses.put(expense);
      if (period != null) await _markHandled(template.id, period);
    });
  }

  /// Bỏ qua 1 kỳ (VD tháng này không phải trả) — không tạo giao dịch.
  Future<void> skipPeriod(FixedExpense template, int period) async {
    await _db.writeTxn(() => _markHandled(template.id, period));
  }

  Future<void> _markHandled(int templateId, int period) async {
    // Đọc lại bản mới nhất trong DB: object UI đang giữ có thể đã cũ
    final fresh = await _db.fixedExpenses.get(templateId);
    if (fresh == null) return;
    final current = fresh.lastHandledPeriod;
    if (current == null || period > current) {
      fresh.lastHandledPeriod = period;
      await _db.fixedExpenses.put(fresh);
    }
  }

  /// Stream theo dõi thay đổi (khi thêm/xóa template).
  Stream<void> watchChanges() {
    return _db.fixedExpenses.watchLazy();
  }
}
