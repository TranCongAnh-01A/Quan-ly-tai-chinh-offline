import 'package:flutter/material.dart' show Color;
import 'package:isar_community/isar.dart';

import '../../core/constants/categories.dart' show categoryColorOptions;
import '../../core/constants/wallets.dart';
import '../../services/database_service.dart';
import '../models/expense.dart';
import '../models/fixed_expense.dart';
import '../models/wallet.dart';

/// Repository ví / tài khoản.
class WalletRepository {
  Isar get _db => DatabaseService.instance;

  static WalletInfo toDisplay(Wallet w) => WalletInfo(
        key: w.key,
        name: w.name,
        icon: walletIconForKey(w.iconKey),
        iconKey: w.iconKey,
        color: Color(w.colorValue),
        initialBalance: w.initialBalance,
        isDefault: w.isDefault,
        isArchived: w.isArchived,
      );

  Future<List<WalletInfo>> getAll() async {
    final rows = await _db.wallets.where().findAll();
    rows.sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });
    return rows.map(toDisplay).toList();
  }

  /// Seed 2 ví mặc định nếu thiếu. Gọi lúc mở app.
  Future<void> ensureDefaults() async {
    await _db.writeTxn(() => repairInTxn(_db));
  }

  /// Seed ví mặc định + tạo lại ví mà giao dịch đang trỏ tới nhưng không có
  /// trong DB (khôi phục backup thiếu bảng ví). Phải chạy trong writeTxn.
  static Future<void> repairInTxn(Isar db) async {
    final known =
        (await db.wallets.where().findAll()).map((w) => w.key).toSet();

    for (var i = 0; i < defaultWallets.length; i++) {
      final def = defaultWallets[i];
      if (known.contains(def.key)) continue;
      await db.wallets.put(Wallet()
        ..key = def.key
        ..name = def.name
        ..iconKey = def.iconKey
        ..colorValue = def.color.toARGB32()
        ..sortOrder = i
        ..isDefault = true);
      known.add(def.key);
    }

    final referenced = <String>{};
    for (final e in await db.expenses.where().findAll()) {
      referenced.add(e.effectiveWalletKey);
      final to = e.effectiveToWalletKey;
      if (to != null) referenced.add(to);
    }
    for (final f in await db.fixedExpenses.where().findAll()) {
      if (f.walletKey != null) referenced.add(f.walletKey!);
    }

    var order = known.length;
    var n = 1;
    for (final key in referenced) {
      if (key.isEmpty || known.contains(key)) continue;
      await db.wallets.put(Wallet()
        ..key = key
        ..name = 'Ví khôi phục $n'
        ..iconKey = 'wallet'
        ..colorValue = categoryColorOptions.last.toARGB32()
        ..sortOrder = order++);
      n++;
    }
  }

  Future<String> add({
    required String name,
    required String iconKey,
    required int colorValue,
    required double initialBalance,
  }) async {
    final key = 'w_${DateTime.now().microsecondsSinceEpoch}';
    await _db.writeTxn(() async {
      final last =
          await _db.wallets.where().sortBySortOrderDesc().findFirst();
      await _db.wallets.put(Wallet()
        ..key = key
        ..name = name
        ..iconKey = iconKey
        ..colorValue = colorValue
        ..initialBalance = initialBalance
        ..sortOrder = (last?.sortOrder ?? 0) + 1);
    });
    return key;
  }

  Future<void> update(
    String key, {
    String? name,
    String? iconKey,
    int? colorValue,
    double? initialBalance,
    bool? isArchived,
  }) async {
    await _db.writeTxn(() async {
      final row = await _db.wallets.getByKey(key);
      if (row == null) return;
      if (name != null) row.name = name;
      if (iconKey != null) row.iconKey = iconKey;
      if (colorValue != null) row.colorValue = colorValue;
      if (initialBalance != null) row.initialBalance = initialBalance;
      if (isArchived != null) {
        if (isArchived) {
          final activeCount =
              await _db.wallets.filter().isArchivedEqualTo(false).count();
          if (!row.isArchived && activeCount <= 1) {
            throw StateError('Phải còn ít nhất 1 ví đang dùng');
          }
        }
        row.isArchived = isArchived;
      }
      await _db.wallets.put(row);
    });
  }

  /// Số giao dịch đang dùng ví (kể cả giao dịch cũ trỏ ngầm qua FundingSource).
  Future<int> usageCount(String key) async {
    final all = await _db.expenses.where().findAll();
    return all
        .where((e) =>
            e.effectiveWalletKey == key || e.effectiveToWalletKey == key)
        .length;
  }

  /// Xóa ví chưa có giao dịch nào. Ví đã có giao dịch thì chỉ được đóng
  /// (lưu trữ) — xóa sẽ làm sai số dư các ví còn lại.
  Future<void> delete(String key) async {
    await _db.writeTxn(() async {
      final row = await _db.wallets.getByKey(key);
      if (row == null) return;
      if (row.isDefault) {
        throw StateError('Không thể xóa ví mặc định "${row.name}"');
      }
      if (await usageCount(key) > 0) {
        throw StateError('Ví đã có giao dịch, chỉ có thể đóng ví');
      }
      final fixed =
          await _db.fixedExpenses.filter().walletKeyEqualTo(key).findAll();
      for (final f in fixed) {
        f.walletKey = null;
      }
      await _db.fixedExpenses.putAll(fixed);
      await _db.wallets.delete(row.id);
    });
  }

  Stream<void> watchChanges() => _db.wallets.watchLazy();
}
