import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:mone_jour/core/constants/categories.dart';
import 'package:mone_jour/data/models/budget.dart';
import 'package:mone_jour/data/models/expense.dart';
import 'package:mone_jour/data/models/fixed_expense.dart';
import 'package:mone_jour/data/models/journal.dart';
import 'package:mone_jour/data/models/transaction_category.dart';
import 'package:mone_jour/data/repositories/category_repository.dart';
import 'package:mone_jour/services/database_service.dart';
import 'package:mone_jour/services/export_service.dart';
import 'package:mone_jour/services/import_service.dart';

/// Test CategoryRepository với Isar THẬT (không mock) trong thư mục tạm.
///
/// Thư viện native lấy từ gói isar_community_flutter_libs có sẵn trong pub
/// cache. Máy không có bản cho hệ điều hành đang chạy thì bỏ qua test.
Future<String?> _nativeIsarLibrary() async {
  // `flutter test` không hỗ trợ Isolate.resolvePackageUri → đọc thẳng
  // package_config.json để tìm thư mục của gói.
  final config = File('.dart_tool/package_config.json');
  if (!config.existsSync()) return null;
  final packages = (jsonDecode(await config.readAsString())
      as Map<String, dynamic>)['packages'] as List<dynamic>;
  final entry = packages.cast<Map<String, dynamic>>().where(
        (p) => p['name'] == 'isar_community_flutter_libs',
      );
  if (entry.isEmpty) return null;

  var rootUri = entry.first['rootUri'] as String;
  if (!rootUri.endsWith('/')) rootUri = '$rootUri/';
  final root = config.parent.uri.resolve(rootUri);
  final candidates = {
    Abi.windowsX64: root.resolve('windows/libisar.dll'),
    Abi.linuxX64: root.resolve('linux/libisar.so'),
  };
  final uri = candidates[Abi.current()];
  if (uri == null) return null;
  final path = File.fromUri(uri).path;
  return File(path).existsSync() ? path : null;
}

Expense _expense(String category, {bool isIncome = false}) => Expense()
  ..amount = 10000
  ..category = category
  ..date = DateTime(2026, 11, 1)
  ..isIncome = isIncome
  ..createdAt = DateTime(2026, 11, 1);

void main() {
  late Isar isar;
  late Directory dir;
  late CategoryRepository repo;
  String? skipReason;

  setUpAll(() async {
    final lib = await _nativeIsarLibrary();
    if (lib == null) {
      skipReason = 'Không tìm thấy thư viện Isar native cho máy này';
      return;
    }
    await Isar.initializeIsarCore(libraries: {Abi.current(): lib});
  });

  setUp(() async {
    if (skipReason != null) return;
    dir = await Directory.systemTemp.createTemp('monejour_category_test');
    isar = await Isar.open(
      [
        ExpenseSchema,
        JournalSchema,
        FixedExpenseSchema,
        BudgetSchema,
        TransactionCategorySchema,
      ],
      directory: dir.path,
      name: 'test_${DateTime.now().microsecondsSinceEpoch}',
    );
    DatabaseService.useInstanceForTest(isar);
    repo = CategoryRepository();
  });

  tearDown(() async {
    if (skipReason != null) return;
    await isar.close(deleteFromDisk: true);
    DatabaseService.useInstanceForTest(null);
    await dir.delete(recursive: true);
  });

  test('ensureDefaults seed đủ danh mục mặc định và chạy lại không nhân đôi',
      () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    await repo.ensureDefaults();
    await repo.ensureDefaults();

    final all = await repo.getAll();
    expect(all.map((c) => c.id), defaultExpenseCategories.map((c) => c.id));
    expect(all.every((c) => c.isDefault), isTrue);
  });

  test('add + update + reorder', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    await repo.ensureDefaults();
    final key = await repo.add(
      name: 'Cà phê',
      iconKey: 'coffee',
      colorValue: 0xFF000000,
      isIncome: false,
    );

    var all = await repo.getAll();
    expect(all.last.id, key, reason: 'Danh mục mới đứng cuối');

    await repo.update(key, name: 'Cafe', isHidden: true);
    all = await repo.getAll();
    final edited = all.firstWhere((c) => c.id == key);
    expect(edited.name, 'Cafe');
    expect(edited.isHidden, isTrue);

    final newOrder = [key, ...all.where((c) => c.id != key).map((c) => c.id)];
    await repo.reorder(newOrder);
    expect((await repo.getAll()).first.id, key);
  });

  test('Không ẩn được "Khác"/"Thu nhập", không xóa được danh mục mặc định',
      () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    await repo.ensureDefaults();
    expect(() => repo.update('other', isHidden: true), throwsStateError);
    expect(() => repo.delete('food'), throwsStateError);
  });

  test('Xóa danh mục: chuyển giao dịch + khoản cố định, xóa hạn mức', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    await repo.ensureDefaults();
    final spend = await repo.add(
      name: 'Thú cưng',
      iconKey: 'pet',
      colorValue: 0xFF000000,
      isIncome: false,
    );
    final earn = await repo.add(
      name: 'Thưởng',
      iconKey: 'bonus',
      colorValue: 0xFF000000,
      isIncome: true,
    );

    await isar.writeTxn(() async {
      await isar.expenses.putAll([
        _expense(spend),
        _expense(spend),
        _expense(earn, isIncome: true),
        _expense('food'),
      ]);
      await isar.budgets.put(Budget()
        ..categoryId = spend
        ..amountLimit = 500000
        ..month = 11
        ..year = 2026);
      await isar.fixedExpenses.put(FixedExpense()
        ..title = 'Hạt cho mèo'
        ..amount = 200000
        ..categoryId = spend
        ..createdAt = DateTime(2026, 11, 1));
    });

    final usage = await repo.usageOf(spend);
    expect(usage.expenses, 2);
    expect(usage.budgets, 1);
    expect(usage.fixedExpenses, 1);

    await repo.delete(spend);
    await repo.delete(earn);

    final expenses = await isar.expenses.where().findAll();
    expect(
      expenses.map((e) => e.category),
      unorderedEquals(['other', 'other', 'income', 'food']),
    );
    expect(await isar.budgets.count(), 0);
    expect((await isar.fixedExpenses.where().findFirst())!.categoryId, 'other');
    expect((await repo.getAll()).any((c) => c.id == spend || c.id == earn),
        isFalse);
  });

  test('repairInTxn tạo lại danh mục mà dữ liệu nhập vào đang trỏ tới',
      () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    await isar.writeTxn(() async {
      await isar.expenses.putAll([
        _expense('c_lost'),
        _expense('c_lost_income', isIncome: true),
        _expense('food'),
        Expense()
          ..amount = 1
          ..category = 'transfer'
          ..isTransfer = true
          ..isIncome = false
          ..date = DateTime(2026)
          ..createdAt = DateTime(2026),
      ]);
      await CategoryRepository.repairInTxn(isar);
    });

    final all = await repo.getAll();
    final ids = all.map((c) => c.id).toSet();
    expect(ids, containsAll(defaultExpenseCategories.map((c) => c.id)));
    expect(ids, containsAll(['c_lost', 'c_lost_income']));
    expect(ids.contains('transfer'), isFalse,
        reason: 'Chuyển tiền không phải danh mục');
    expect(all.firstWhere((c) => c.id == 'c_lost_income').isIncome, isTrue);
  });

  test('Sao lưu JSON rồi khôi phục giữ nguyên danh mục tự tạo', () async {
    if (skipReason != null) return markTestSkipped(skipReason!);
    await repo.ensureDefaults();
    final key = await repo.add(
      name: 'Cà phê',
      iconKey: 'coffee',
      colorValue: 0xFF123456,
      isIncome: false,
    );
    await repo.update('food', name: 'Ăn ngoài', isHidden: true);
    await isar.writeTxn(() => isar.expenses.put(_expense(key)));

    final json = await ExportService().getAllDataAsJsonString();

    // DB rỗng thì import không cần ghi auto-backup (cần path_provider)
    await isar.writeTxn(() => isar.clear());

    expect(await ImportService().importFromJsonString(json), isTrue);

    final all = await repo.getAll();
    final coffee = all.firstWhere((c) => c.id == key);
    expect(coffee.name, 'Cà phê');
    expect(coffee.iconKey, 'coffee');
    expect(coffee.color.toARGB32(), 0xFF123456);
    final food = all.firstWhere((c) => c.id == 'food');
    expect(food.name, 'Ăn ngoài');
    expect(food.isHidden, isTrue);
    expect(all.length, defaultExpenseCategories.length + 1);
    expect((await isar.expenses.where().findFirst())!.category, key);
  });
}
