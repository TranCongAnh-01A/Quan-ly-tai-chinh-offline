import 'package:flutter/material.dart' show Color;
import 'package:isar_community/isar.dart';

import '../../core/constants/categories.dart';
import '../../services/database_service.dart';
import '../models/budget.dart';
import '../models/expense.dart';
import '../models/fixed_expense.dart';
import '../models/transaction_category.dart';

/// Số chỗ đang dùng 1 danh mục — hiện cho người dùng trước khi xóa.
class CategoryUsage {
  final int expenses;
  final int budgets;
  final int fixedExpenses;

  const CategoryUsage({
    this.expenses = 0,
    this.budgets = 0,
    this.fixedExpenses = 0,
  });

  bool get isUnused => expenses == 0 && budgets == 0 && fixedExpenses == 0;
}

/// Repository danh mục thu/chi.
class CategoryRepository {
  Isar get _db => DatabaseService.instance;

  /// Đổi bản ghi Isar sang dạng hiển thị.
  static ExpenseCategory toDisplay(TransactionCategory c) => ExpenseCategory(
        id: c.key,
        name: c.name,
        icon: iconForKey(c.iconKey),
        iconKey: c.iconKey,
        color: Color(c.colorValue),
        isIncome: c.isIncome,
        isDefault: c.isDefault,
        isHidden: c.isHidden,
      );

  static TransactionCategory _fromDefault(ExpenseCategory c, int order) =>
      TransactionCategory()
        ..key = c.id
        ..name = c.name
        ..iconKey = c.iconKey
        ..colorValue = c.color.toARGB32()
        ..isIncome = c.isIncome
        ..sortOrder = order
        ..isDefault = true;

  /// Toàn bộ danh mục, đã sắp theo thứ tự hiển thị.
  Future<List<ExpenseCategory>> getAll() async {
    final rows = await _db.transactionCategorys.where().findAll();
    rows.sort((a, b) {
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : a.id.compareTo(b.id);
    });
    return rows.map(toDisplay).toList();
  }

  /// Bổ sung các danh mục mặc định còn thiếu.
  ///
  /// Gọi lúc mở app và sau khi khôi phục backup: backup đời cũ không chứa
  /// danh mục, mà khôi phục thì xóa sạch DB trước khi ghi.
  Future<void> ensureDefaults() async {
    await _db.writeTxn(() => _ensureDefaultsInTxn(_db));
  }

  /// Phần lõi của [ensureDefaults], chạy được bên trong 1 writeTxn có sẵn.
  static Future<void> _ensureDefaultsInTxn(Isar db) async {
    final existing = (await db.transactionCategorys.where().findAll())
        .map((c) => c.key)
        .toSet();

    for (var i = 0; i < defaultExpenseCategories.length; i++) {
      final def = defaultExpenseCategories[i];
      if (existing.contains(def.id)) continue;
      await db.transactionCategorys.put(_fromDefault(def, i));
    }
  }

  /// Đảm bảo DB có đủ danh mục mặc định, và mọi mã danh mục mà giao dịch/
  /// hạn mức/khoản cố định đang trỏ tới đều tồn tại.
  ///
  /// Dùng sau khi nhập CSV hoặc backup cũ: dữ liệu có thể trỏ tới danh mục tự
  /// tạo mà file không mang theo. Tạo lại 1 danh mục tạm để giao dịch không bị
  /// gộp nhầm vào "Khác"; người dùng đổi tên/icon sau.
  ///
  /// Phải gọi BÊN TRONG writeTxn của thao tác import.
  static Future<void> repairInTxn(Isar db) async {
    await _ensureDefaultsInTxn(db);

    final known = (await db.transactionCategorys.where().findAll())
        .map((c) => c.key)
        .toSet();

    final referenced = <String, bool>{}; // key → isIncome
    for (final e in await db.expenses.where().findAll()) {
      if (!e.countsAsIncomeOrExpense) continue;
      referenced.putIfAbsent(e.category, () => e.isIncome);
    }
    for (final b in await db.budgets.where().findAll()) {
      referenced.putIfAbsent(b.categoryId, () => false);
    }
    for (final f in await db.fixedExpenses.where().findAll()) {
      referenced.putIfAbsent(f.categoryId, () => false);
    }

    var order = known.length;
    var n = 1;
    for (final entry in referenced.entries) {
      if (entry.key.isEmpty || known.contains(entry.key)) continue;
      await db.transactionCategorys.put(TransactionCategory()
        ..key = entry.key
        ..name = 'Danh mục khôi phục $n'
        ..iconKey = entry.value ? 'income' : 'other'
        ..colorValue = categoryColorOptions.last.toARGB32()
        ..isIncome = entry.value
        ..sortOrder = order++);
      n++;
    }
  }

  /// Tạo danh mục mới, trả về mã của nó.
  Future<String> add({
    required String name,
    required String iconKey,
    required int colorValue,
    required bool isIncome,
  }) async {
    final key = 'c_${DateTime.now().microsecondsSinceEpoch}';
    await _db.writeTxn(() async {
      final last = await _db.transactionCategorys
          .where()
          .sortBySortOrderDesc()
          .findFirst();
      await _db.transactionCategorys.put(TransactionCategory()
        ..key = key
        ..name = name
        ..iconKey = iconKey
        ..colorValue = colorValue
        ..isIncome = isIncome
        ..sortOrder = (last?.sortOrder ?? 0) + 1);
    });
    return key;
  }

  /// Sửa tên/icon/màu/ẩn của danh mục. Không đổi được loại thu/chi: giao dịch
  /// cũ đã gắn với loại đó.
  Future<void> update(
    String key, {
    String? name,
    String? iconKey,
    int? colorValue,
    bool? isHidden,
  }) async {
    await _db.writeTxn(() async {
      final row = await _db.transactionCategorys.getByKey(key);
      if (row == null) return;
      if (name != null) row.name = name;
      if (iconKey != null) row.iconKey = iconKey;
      if (colorValue != null) row.colorValue = colorValue;
      if (isHidden != null) {
        if (isHidden && protectedCategoryIds.contains(key)) {
          throw StateError('Không thể ẩn danh mục "${row.name}"');
        }
        row.isHidden = isHidden;
      }
      await _db.transactionCategorys.put(row);
    });
  }

  /// Ghi lại thứ tự hiển thị theo danh sách mã [orderedKeys].
  Future<void> reorder(List<String> orderedKeys) async {
    await _db.writeTxn(() async {
      final rows = await _db.transactionCategorys.getAllByKey(orderedKeys);
      for (var i = 0; i < rows.length; i++) {
        final row = rows[i];
        if (row == null) continue;
        row.sortOrder = i;
      }
      await _db.transactionCategorys.putAll(rows.whereType<TransactionCategory>().toList());
    });
  }

  Future<CategoryUsage> usageOf(String key) async {
    return CategoryUsage(
      expenses: await _db.expenses.filter().categoryEqualTo(key).count(),
      budgets: await _db.budgets.filter().categoryIdEqualTo(key).count(),
      fixedExpenses:
          await _db.fixedExpenses.filter().categoryIdEqualTo(key).count(),
    );
  }

  /// Xóa danh mục tự tạo.
  ///
  /// Giao dịch và khoản cố định chuyển sang danh mục dự phòng cùng loại
  /// ("Khác" hoặc "Thu nhập"). Hạn mức của danh mục bị xóa thì xóa luôn:
  /// chuyển sang "Khác" sẽ đụng hạn mức "Khác" sẵn có của cùng tháng.
  Future<void> delete(String key) async {
    await _db.writeTxn(() async {
      final row = await _db.transactionCategorys.getByKey(key);
      if (row == null) return;
      if (row.isDefault) {
        throw StateError('Không thể xóa danh mục mặc định "${row.name}"');
      }

      final target =
          row.isIncome ? defaultIncomeCategoryId : fallbackExpenseCategoryId;

      final expenses =
          await _db.expenses.filter().categoryEqualTo(key).findAll();
      for (final e in expenses) {
        e.category = target;
      }
      await _db.expenses.putAll(expenses);

      final fixed =
          await _db.fixedExpenses.filter().categoryIdEqualTo(key).findAll();
      for (final f in fixed) {
        f.categoryId = target;
      }
      await _db.fixedExpenses.putAll(fixed);

      await _db.budgets.filter().categoryIdEqualTo(key).deleteAll();

      await _db.transactionCategorys.delete(row.id);
    });
  }

  Stream<void> watchChanges() => _db.transactionCategorys.watchLazy();
}
