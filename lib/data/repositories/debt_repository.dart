import 'package:isar_community/isar.dart';

import '../../services/database_service.dart';
import '../models/debt.dart';
import '../models/expense.dart';

/// Mã "danh mục" của dòng tiền vay nợ. Không phải danh mục thật (không
/// hiện trong bộ chọn, không vào thống kê) — chỉ để trường bắt buộc có giá trị.
const String debtCategoryId = 'debt';

/// Khoản vay kèm tình trạng trả.
class DebtSummary {
  final Debt debt;

  /// Tổng đã trả (người ta trả mình nếu cho vay, mình trả nếu đi vay).
  final double repaid;

  /// Các dòng tiền của khoản này, mới nhất trước.
  final List<Expense> entries;

  const DebtSummary({
    required this.debt,
    required this.repaid,
    required this.entries,
  });

  double get remaining {
    final r = debt.amount - repaid;
    return r < 0 ? 0 : r;
  }

  bool get isSettled => remaining <= 0;

  bool isOverdue(DateTime now) {
    final due = debt.dueDate;
    if (due == null || isSettled) return false;
    return DateTime(now.year, now.month, now.day)
        .isAfter(DateTime(due.year, due.month, due.day));
  }

  /// Tính từ danh sách dòng tiền: dòng "trả" là dòng NGƯỢC chiều với lúc
  /// phát sinh (cho vay = tiền ra, nên tiền vào là được trả; đi vay thì ngược lại).
  static DebtSummary from(Debt debt, List<Expense> entries) {
    final repaid = entries
        .where((e) => isRepayment(debt, e))
        .fold<double>(0, (sum, e) => sum + e.amount);
    final sorted = [...entries]..sort((a, b) => b.date.compareTo(a.date));
    return DebtSummary(debt: debt, repaid: repaid, entries: sorted);
  }

  static bool isRepayment(Debt debt, Expense e) =>
      debt.isLending ? e.isIncome : !e.isIncome;
}

class DebtRepository {
  Isar get _db => DatabaseService.instance;

  Future<List<DebtSummary>> getAll() async {
    final debts = await _db.debts.where().findAll();
    final rows =
        await _db.expenses.filter().isDebtEqualTo(true).findAll();
    final byDebt = <int, List<Expense>>{};
    for (final e in rows) {
      if (e.debtId == null) continue;
      byDebt.putIfAbsent(e.debtId!, () => []).add(e);
    }
    return debts
        .map((d) => DebtSummary.from(d, byDebt[d.id] ?? const []))
        .toList();
  }

  static String _entryNote(Debt d, {required bool repayment}) {
    final who = d.personName;
    if (d.isLending) return repayment ? '$who trả nợ' : 'Cho $who vay';
    return repayment ? 'Trả nợ $who' : 'Vay $who';
  }

  static Expense _entry(
    Debt debt, {
    required double amount,
    required String walletKey,
    required DateTime date,
    required bool repayment,
    String? note,
  }) {
    // Tiền vào ví: cho vay được trả, hoặc nhận tiền đi vay
    final moneyIn = debt.isLending ? repayment : !repayment;
    return Expense()
      ..amount = amount
      ..category = debtCategoryId
      ..note = note?.trim().isNotEmpty == true
          ? '${_entryNote(debt, repayment: repayment)} · ${note!.trim()}'
          : _entryNote(debt, repayment: repayment)
      ..date = date
      ..isIncome = moneyIn
      ..createdAt = DateTime.now()
      ..isDebt = true
      ..debtId = debt.id
      ..walletKey = walletKey
      ..source =
          walletKey == cashWalletKey ? FundingSource.cash : FundingSource.bank;
  }

  /// Tạo khoản vay. [walletKey] khác null thì ghi luôn dòng tiền đưa/nhận
  /// vào ví đó; null khi khoản vay có từ trước lúc dùng app (tiền đã đi rồi).
  Future<int> add({
    required String personName,
    required bool isLending,
    required double amount,
    required DateTime date,
    DateTime? dueDate,
    String? note,
    String? walletKey,
  }) async {
    final debt = Debt()
      ..personName = personName.trim()
      ..isLending = isLending
      ..amount = amount
      ..date = date
      ..dueDate = dueDate
      ..note = note
      ..createdAt = DateTime.now();

    return _db.writeTxn(() async {
      final id = await _db.debts.put(debt);
      if (walletKey != null) {
        await _db.expenses.put(_entry(
          debt,
          amount: amount,
          walletKey: walletKey,
          date: date,
          repayment: false,
        ));
      }
      return id;
    });
  }

  /// Sửa thông tin khoản vay (không đụng các dòng tiền đã ghi).
  Future<void> update(Debt debt) async {
    await _db.writeTxn(() => _db.debts.put(debt));
  }

  /// Ghi 1 lần trả nợ (một phần hoặc toàn bộ).
  Future<void> addRepayment(
    int debtId, {
    required double amount,
    required String walletKey,
    required DateTime date,
    String? note,
  }) async {
    await _db.writeTxn(() async {
      final debt = await _db.debts.get(debtId);
      if (debt == null) throw StateError('Khoản vay không còn tồn tại');
      await _db.expenses.put(_entry(
        debt,
        amount: amount,
        walletKey: walletKey,
        date: date,
        repayment: true,
        note: note,
      ));
    });
  }

  /// Xóa khoản vay. [deleteEntries]: xóa luôn các dòng tiền (số dư ví quay
  /// lại như chưa từng vay); false thì giữ dòng tiền trong lịch sử.
  Future<void> delete(int debtId, {required bool deleteEntries}) async {
    await _db.writeTxn(() async {
      final rows =
          await _db.expenses.filter().debtIdEqualTo(debtId).findAll();
      if (deleteEntries) {
        await _db.expenses.deleteAll(rows.map((e) => e.id).toList());
      } else {
        // Thành dòng tiền mồ côi: vẫn là vay nợ (không vào thống kê)
        for (final e in rows) {
          e.debtId = null;
        }
        await _db.expenses.putAll(rows);
      }
      await _db.debts.delete(debtId);
    });
  }

  Stream<void> watchChanges() => _db.debts.watchLazy();
}
