import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:mone_jour/core/constants/wallets.dart';
import 'package:mone_jour/core/utils/recurrence.dart';
import 'package:mone_jour/core/utils/wallet_balance.dart';
import 'package:mone_jour/data/models/expense.dart';
import 'package:mone_jour/data/models/fixed_expense.dart';
import 'package:mone_jour/data/models/journal.dart';
import 'package:mone_jour/data/models/savings_goal.dart';
import 'package:mone_jour/data/repositories/debt_repository.dart';
import 'package:mone_jour/data/repositories/expense_repository.dart';
import 'package:mone_jour/data/repositories/fixed_expense_repository.dart';
import 'package:mone_jour/data/repositories/savings_goal_repository.dart';
import 'package:mone_jour/data/repositories/wallet_repository.dart';
import 'package:mone_jour/services/export_service.dart';
import 'package:mone_jour/services/import_service.dart';

import '../helpers/real_isar.dart';

Expense tx(
  double amount, {
  bool isIncome = false,
  String category = 'food',
  String? walletKey,
  FundingSource source = FundingSource.cash,
  bool isTransfer = false,
  String? toWalletKey,
  DateTime? date,
}) =>
    Expense()
      ..amount = amount
      ..category = category
      ..isIncome = isIncome
      ..walletKey = walletKey
      ..source = source
      ..isTransfer = isTransfer
      ..toWalletKey = toWalletKey
      ..date = date ?? DateTime(2026, 11, 10)
      ..createdAt = DateTime(2026, 11, 10);

void main() {
  // ── Phần không cần DB ──────────────────────────────────────────────────

  group('Ví của giao dịch đời cũ (chưa có walletKey)', () {
    test('Suy ra từ FundingSource', () {
      expect(tx(1, source: FundingSource.cash).effectiveWalletKey, 'cash');
      expect(tx(1, source: FundingSource.bank).effectiveWalletKey, 'bank');
      expect(tx(1, walletKey: 'w_1').effectiveWalletKey, 'w_1');
    });

    test('Chuyển tiền cũ: đích là quỹ còn lại', () {
      final t = tx(1, isTransfer: true, source: FundingSource.cash);
      expect(t.effectiveToWalletKey, 'bank');
      expect(tx(1).effectiveToWalletKey, isNull);
    });
  });

  group('computeWalletBalances', () {
    const wallets = [
      WalletInfo(key: 'cash', name: 'TM', icon: Icons.wallet, iconKey: 'cash', color: Color(0xFF000000), initialBalance: 100000),
      WalletInfo(key: 'momo', name: 'Momo', icon: Icons.wallet, iconKey: 'ewallet', color: Color(0xFF000000)),
    ];

    test('Số dư ban đầu + thu − chi, chuyển tiền giữa 2 ví', () {
      final b = computeWalletBalances([
        tx(500000, isIncome: true, walletKey: 'momo'),
        tx(30000, walletKey: 'cash'),
        tx(200000, walletKey: 'momo', isTransfer: true, toWalletKey: 'cash'),
      ], wallets);
      expect(b['cash'], 100000 - 30000 + 200000);
      expect(b['momo'], 500000 - 200000);
    });

    test('Dòng tiền vay nợ đổi số dư ví', () {
      final lend = tx(50000, walletKey: 'cash')..isDebt = true;
      expect(computeWalletBalances([lend], wallets)['cash'], 50000);
    });
  });

  // ── Phần chạy với Isar thật ────────────────────────────────────────────

  late Isar isar;
  late Directory dir;
  String? skip;

  setUpAll(() async => skip = await RealIsar.initCore());
  setUp(() async {
    if (skip != null) return;
    (isar, dir) = await RealIsar.open();
    await WalletRepository().ensureDefaults();
  });
  tearDown(() async {
    if (skip == null) await RealIsar.close(isar, dir);
  });

  group('WalletRepository', () {
    test('Seed 2 ví mặc định, không xóa được ví mặc định', () async {
      if (skip != null) return markTestSkipped(skip!);
      final repo = WalletRepository();
      expect((await repo.getAll()).map((w) => w.key), ['cash', 'bank']);
      expect(() => repo.delete('cash'), throwsStateError);
    });

    test('Ví đã có giao dịch (kể cả trỏ ngầm qua source) không xóa được', () async {
      if (skip != null) return markTestSkipped(skip!);
      final repo = WalletRepository();
      final key = await repo.add(
          name: 'Momo', iconKey: 'ewallet', colorValue: 0, initialBalance: 0);
      await isar.writeTxn(() => isar.expenses.put(tx(1000, walletKey: key)));
      expect(await repo.usageCount(key), 1);
      expect(() => repo.delete(key), throwsStateError);

      final unused = await repo.add(
          name: 'Thẻ', iconKey: 'card', colorValue: 0, initialBalance: 0);
      await repo.delete(unused);
      expect((await repo.getAll()).any((w) => w.key == unused), isFalse);
    });

    test('Không được đóng ví đang dùng cuối cùng', () async {
      if (skip != null) return markTestSkipped(skip!);
      final repo = WalletRepository();
      await repo.update('bank', isArchived: true);
      expect(() => repo.update('cash', isArchived: true), throwsStateError);
    });

    test('repairInTxn tạo lại ví mà giao dịch trỏ tới', () async {
      if (skip != null) return markTestSkipped(skip!);
      await isar.writeTxn(() async {
        await isar.expenses.put(tx(1, walletKey: 'w_lost'));
        await WalletRepository.repairInTxn(isar);
      });
      final keys = (await WalletRepository().getAll()).map((w) => w.key);
      expect(keys, containsAll(['cash', 'bank', 'w_lost']));
    });
  });

  group('Khoản cố định: chỉ trừ tiền khi xác nhận', () {
    Future<FixedExpense> addTemplate() async {
      final t = FixedExpense()
        ..title = 'Tiền nhà'
        ..amount = 3000000
        ..categoryId = 'bills'
        ..createdAt = DateTime(2026, 10, 1)
        ..dueDay = 5
        ..lastHandledPeriod = 202610;
      await FixedExpenseRepository().add(t);
      return t;
    }

    test('Tới hạn mà chưa xác nhận thì KHÔNG có giao dịch nào', () async {
      if (skip != null) return markTestSkipped(skip!);
      final t = await addTemplate();
      expect(Recurrence.pendingPeriod(t, DateTime(2026, 11, 20)), 202611);
      expect(await isar.expenses.count(), 0);
    });

    test('Xác nhận: tạo giao dịch đúng ví, số tiền thực trả, đánh dấu kỳ', () async {
      if (skip != null) return markTestSkipped(skip!);
      final t = await addTemplate();
      await FixedExpenseRepository().executeFixedExpense(
        t,
        walletKey: 'bank',
        period: 202611,
        amount: 3200000,
      );

      final e = (await isar.expenses.where().findAll()).single;
      expect(e.amount, 3200000);
      expect(e.effectiveWalletKey, 'bank');
      expect(e.isFixed, isTrue);
      final fresh = (await isar.fixedExpenses.get(t.id))!;
      expect(fresh.lastHandledPeriod, 202611);
      expect(Recurrence.pendingPeriod(fresh, DateTime(2026, 11, 20)), isNull);
    });

    test('Bỏ qua kỳ: không tạo giao dịch nhưng hết chờ', () async {
      if (skip != null) return markTestSkipped(skip!);
      final t = await addTemplate();
      await FixedExpenseRepository().skipPeriod(t, 202611);
      expect(await isar.expenses.count(), 0);
      expect((await isar.fixedExpenses.get(t.id))!.lastHandledPeriod, 202611);
    });

    test('Xác nhận kỳ cũ không lùi kỳ đã xử lý mới hơn', () async {
      if (skip != null) return markTestSkipped(skip!);
      final t = await addTemplate();
      await FixedExpenseRepository().skipPeriod(t, 202612);
      await FixedExpenseRepository().skipPeriod(t, 202611);
      expect((await isar.fixedExpenses.get(t.id))!.lastHandledPeriod, 202612);
    });
  });

  group('Vay / nợ', () {
    test('Cho vay trừ ví, được trả cộng ví, không tính vào thu chi', () async {
      if (skip != null) return markTestSkipped(skip!);
      final repo = DebtRepository();
      final id = await repo.add(
        personName: 'An',
        isLending: true,
        amount: 1000000,
        date: DateTime(2026, 11, 1),
        walletKey: 'cash',
      );
      await repo.addRepayment(id,
          amount: 400000, walletKey: 'bank', date: DateTime(2026, 11, 15));

      final s = (await repo.getAll()).single;
      expect(s.repaid, 400000);
      expect(s.remaining, 600000);
      expect(s.isSettled, isFalse);

      final all = await isar.expenses.where().findAll();
      final b = computeWalletBalances(all, WalletRegistry.all);
      expect(b['cash'], -1000000);
      expect(b['bank'], 400000);

      final exp = ExpenseRepository();
      final start = DateTime(2026, 11, 1), end = DateTime(2026, 11, 30);
      expect(await exp.getTotalExpense(start, end), 0);
      expect(await exp.getTotalIncome(start, end), 0);
    });

    test('Đi vay không ghi ví (khoản có từ trước) rồi trả hết', () async {
      if (skip != null) return markTestSkipped(skip!);
      final repo = DebtRepository();
      final id = await repo.add(
        personName: 'Bình',
        isLending: false,
        amount: 500000,
        date: DateTime(2026, 10, 1),
      );
      expect(await isar.expenses.count(), 0);
      await repo.addRepayment(id,
          amount: 500000, walletKey: 'cash', date: DateTime(2026, 11, 2));
      final s = (await repo.getAll()).single;
      expect(s.isSettled, isTrue);
      final e = (await isar.expenses.where().findAll()).single;
      expect(e.isIncome, isFalse, reason: 'Trả nợ là tiền ra');
    });

    test('Xóa khoản: chọn xóa cả dòng tiền hoặc giữ lại', () async {
      if (skip != null) return markTestSkipped(skip!);
      final repo = DebtRepository();
      final a = await repo.add(
          personName: 'A', isLending: true, amount: 1, date: DateTime(2026), walletKey: 'cash');
      final b = await repo.add(
          personName: 'B', isLending: true, amount: 1, date: DateTime(2026), walletKey: 'cash');

      await repo.delete(a, deleteEntries: true);
      await repo.delete(b, deleteEntries: false);

      final rows = await isar.expenses.where().findAll();
      expect(rows.length, 1);
      expect(rows.single.debtId, isNull);
      expect(rows.single.isDebt, isTrue,
          reason: 'Giữ lại vẫn không được tính vào thu chi');
    });
  });

  group('Mục tiêu tiết kiệm', () {
    test('Góp/rút cập nhật tiến độ, không đụng tới giao dịch', () async {
      if (skip != null) return markTestSkipped(skip!);
      final repo = SavingsGoalRepository();
      final id = await repo.save(SavingsGoal()
        ..name = 'Laptop'
        ..targetAmount = 20000000
        ..iconKey = 'savings'
        ..colorValue = 0
        ..createdAt = DateTime(2026, 11, 1)
        ..deadline = DateTime(2027, 4, 30));
      await repo.addEntry(id, 5000000);
      await repo.addEntry(id, -1000000);

      final g = (await repo.getAll()).single;
      expect(g.savedAmount, 4000000);
      expect(g.progress, closeTo(0.2, 1e-9));
      // 11/2026 → 4/2027 = 6 tháng tính cả tháng này
      expect(g.monthlyNeeded(DateTime(2026, 11, 20)), 16000000 / 6);
      expect(await isar.expenses.count(), 0);

      await repo.removeEntry(id, 1);
      expect((await repo.getAll()).single.savedAmount, 5000000);
    });
  });

  test('Sao lưu JSON → khôi phục giữ đủ ví, vay nợ, mục tiêu, lịch lặp', () async {
    if (skip != null) return markTestSkipped(skip!);
    final walletKey = await WalletRepository().add(
        name: 'Momo', iconKey: 'ewallet', colorValue: 0xFF112233, initialBalance: 250000);
    final debtId = await DebtRepository().add(
        personName: 'An', isLending: true, amount: 300000, date: DateTime(2026, 11, 1), walletKey: walletKey);
    await DebtRepository().addRepayment(debtId,
        amount: 100000, walletKey: 'cash', date: DateTime(2026, 11, 3));
    await FixedExpenseRepository().add(FixedExpense()
      ..title = 'Net'
      ..amount = 200000
      ..categoryId = 'bills'
      ..createdAt = DateTime(2026, 9, 1)
      ..dueDay = 31
      ..remind = false
      ..walletKey = walletKey
      ..lastHandledPeriod = 202610);
    final goalId = await SavingsGoalRepository().save(SavingsGoal()
      ..name = 'Du lịch'
      ..targetAmount = 5000000
      ..iconKey = 'travel'
      ..colorValue = 0
      ..createdAt = DateTime(2026, 11, 1));
    await SavingsGoalRepository().addEntry(goalId, 700000, note: 'Lương');

    await isar.writeTxn(() => isar.journals.put(Journal()
      ..content = 'Mệt'
      ..date = DateTime(2026, 11, 3)
      ..mood = 2));

    final json = await ExportService().getAllDataAsJsonString();
    final before = computeWalletBalances(
        await isar.expenses.where().findAll(), await WalletRepository().getAll());

    await isar.writeTxn(() => isar.clear());
    // DB rỗng nên import không cần ghi auto-backup (cần path_provider)
    expect(await ImportService().importFromJsonString(json), isTrue);

    final wallets = await WalletRepository().getAll();
    final momo = wallets.firstWhere((w) => w.key == walletKey);
    expect(momo.name, 'Momo');
    expect(momo.initialBalance, 250000);

    final after = computeWalletBalances(await isar.expenses.where().findAll(), wallets);
    expect(after, before);

    final debt = (await DebtRepository().getAll()).single;
    expect(debt.debt.id, debtId);
    expect(debt.remaining, 200000);

    final f = (await isar.fixedExpenses.where().findAll()).single;
    expect(f.dueDay, 31);
    expect(f.remind, isFalse);
    expect(f.walletKey, walletKey);
    expect(f.lastHandledPeriod, 202610);

    expect((await isar.journals.where().findFirst())!.mood, 2);

    final g = (await SavingsGoalRepository().getAll()).single;
    expect(g.savedAmount, 700000);
    expect(g.entries.single.note, 'Lương');
  });
}
