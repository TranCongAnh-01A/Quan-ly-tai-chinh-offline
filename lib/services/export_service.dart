import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'database_service.dart';
import '../data/models/expense.dart';
import '../data/models/budget.dart';
import '../data/models/fixed_expense.dart';
import '../data/models/journal.dart';
import '../data/models/transaction_category.dart';
import '../data/models/wallet.dart';
import '../data/models/debt.dart';
import '../data/models/savings_goal.dart';

import '../core/utils/receipt_storage.dart';
import '../ui/screens/auth/auth_wrapper.dart';

class ExportService {
  Isar get _db => DatabaseService.instance;

  /// Phiên bản định dạng backup. Tăng lên khi cấu trúc thay đổi.
  ///   1: expenses, budgets, fixedExpenses, journals
  ///   2: thêm categories (danh mục tự tạo)
  ///   3: thêm wallets, debts, savingsGoals; giao dịch có walletKey/
  ///      toWalletKey/isDebt/debtId; khoản cố định có lịch lặp
  ///   4: ghi chú có mood
  static const int backupFormatVersion = 4;

  /// Dấu nhận dạng file backup của app.
  ///
  /// Không có nó thì lúc khôi phục không tài nào phân biệt được backup thật
  /// với một file JSON bất kỳ — mà khôi phục thì XÓA SẠCH dữ liệu hiện có.
  static const String backupAppId = 'mone_jour';

  /// Tên file dữ liệu bên trong gói backup .zip
  static const String archiveDataEntry = 'data.json';

  /// Thư mục chứa ảnh hóa đơn bên trong gói backup .zip
  static const String archiveReceiptDir = 'receipts';

  /// Lấy toàn bộ dữ liệu dưới dạng chuỗi JSON (Dùng cho Cloud Sync)
  Future<String> getAllDataAsJsonString() async {
    final expenses = await _db.expenses.where().findAll();
    final budgets = await _db.budgets.where().findAll();
    final fixedExpenses = await _db.fixedExpenses.where().findAll();
    final journals = await _db.journals.where().findAll();
    final categories = await _db.transactionCategorys.where().findAll();
    final wallets = await _db.wallets.where().findAll();
    final debts = await _db.debts.where().findAll();
    final goals = await _db.savingsGoals.where().findAll();

    final data = {
      // Metadata để phía import nhận diện và kiểm tra tính hợp lệ
      'appId': backupAppId,
      'version': backupFormatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'expenses': expenses.map((e) => {
            'id': e.id,
            'amount': e.amount,
            'category': e.category,
            'note': e.note,
            'date': e.date.toIso8601String(),
            'isIncome': e.isIncome,
            'createdAt': e.createdAt.toIso8601String(),
            'isFixed': e.isFixed,
            'isTransfer': e.isTransfer,
            'source': e.source.index,
            'receiptImagePath': e.receiptImagePath,
            'walletKey': e.walletKey,
            'toWalletKey': e.toWalletKey,
            'isDebt': e.isDebt,
            'debtId': e.debtId,
          }).toList(),
      'budgets': budgets.map((b) => {
            'id': b.id,
            'categoryId': b.categoryId,
            'amountLimit': b.amountLimit,
            'month': b.month,
            'year': b.year,
          }).toList(),
      'fixedExpenses': fixedExpenses.map((f) => {
            'id': f.id,
            'title': f.title,
            'amount': f.amount,
            'categoryId': f.categoryId,
            'note': f.note,
            // Thiếu trường này thì sau khi khôi phục thứ tự template bị đảo,
            // vì FixedExpenseRepository.getAll() sắp xếp theo createdAt
            'createdAt': f.createdAt.toIso8601String(),
            'dueDay': f.dueDay,
            'remind': f.remind,
            'walletKey': f.walletKey,
            'lastHandledPeriod': f.lastHandledPeriod,
          }).toList(),
      'journals': journals.map((j) => {
            'id': j.id,
            'title': j.title,
            'content': j.content,
            'date': j.date.toIso8601String(),
            'mood': j.mood,
          }).toList(),
      'categories': categories.map(categoryToJson).toList(),
      'wallets': wallets.map(walletToJson).toList(),
      'debts': debts.map(debtToJson).toList(),
      'savingsGoals': goals.map(goalToJson).toList(),
    };

    return jsonEncode(data);
  }

  static Map<String, dynamic> categoryToJson(TransactionCategory c) => {
        'key': c.key,
        'name': c.name,
        'iconKey': c.iconKey,
        'colorValue': c.colorValue,
        'isIncome': c.isIncome,
        'sortOrder': c.sortOrder,
        'isDefault': c.isDefault,
        'isHidden': c.isHidden,
      };

  static Map<String, dynamic> walletToJson(Wallet w) => {
        'key': w.key,
        'name': w.name,
        'iconKey': w.iconKey,
        'colorValue': w.colorValue,
        'initialBalance': w.initialBalance,
        'sortOrder': w.sortOrder,
        'isDefault': w.isDefault,
        'isArchived': w.isArchived,
      };

  static Map<String, dynamic> debtToJson(Debt d) => {
        'id': d.id,
        'personName': d.personName,
        'isLending': d.isLending,
        'amount': d.amount,
        'note': d.note,
        'date': d.date.toIso8601String(),
        'dueDate': d.dueDate?.toIso8601String(),
        'createdAt': d.createdAt.toIso8601String(),
      };

  static Map<String, dynamic> goalToJson(SavingsGoal g) => {
        'id': g.id,
        'name': g.name,
        'targetAmount': g.targetAmount,
        'iconKey': g.iconKey,
        'colorValue': g.colorValue,
        'deadline': g.deadline?.toIso8601String(),
        'createdAt': g.createdAt.toIso8601String(),
        'isClosed': g.isClosed,
        'entries': g.entries
            .map((e) => {
                  'amount': e.amount,
                  'date': e.date?.toIso8601String(),
                  'note': e.note,
                })
            .toList(),
      };

  /// Đóng gói toàn bộ dữ liệu + ảnh hóa đơn thành 1 file ZIP.
  ///
  /// Vì sao không dùng JSON thuần như trước: JSON chỉ lưu ĐƯỜNG DẪN ảnh, không
  /// lưu ảnh. Khôi phục sang máy khác thì mọi ảnh hóa đơn đều mất — mà đổi máy
  /// lại đúng là lúc người ta cần backup nhất.
  ///
  /// Cấu trúc gói:
  ///   data.json            — toàn bộ dữ liệu (giống getAllDataAsJsonString)
  ///   receipts/[tên file]  — ảnh hóa đơn
  Future<List<int>> buildBackupArchive() async {
    final archive = Archive();

    final jsonBytes = utf8.encode(await getAllDataAsJsonString());
    archive.addFile(
      ArchiveFile(archiveDataEntry, jsonBytes.length, jsonBytes),
    );

    final expenses = await _db.expenses.where().findAll();
    final receiptNames = expenses
        .map((e) => e.receiptImagePath)
        .whereType<String>()
        .where((path) => path.isNotEmpty)
        .map(ReceiptStorage.fileNameOf)
        .toSet();

    for (final name in receiptNames) {
      final path = ReceiptStorage.resolve(name);
      if (path == null) continue;

      final file = File(path);
      // Ảnh có thể đã bị xóa ngoài app — bỏ qua, không làm hỏng cả gói backup
      if (!await file.exists()) continue;

      final bytes = await file.readAsBytes();
      archive.addFile(
        ArchiveFile('$archiveReceiptDir/$name', bytes.length, bytes),
      );
    }

    return ZipEncoder().encode(archive);
  }

  /// Xuất toàn bộ dữ liệu ra file JSON duy nhất và share
  ///
  /// Ghi vào thư mục tạm chứ không phải documents: đây là file trung gian để
  /// đưa cho Share sheet, giữ lại trong documents chỉ làm phình dung lượng app
  /// sau mỗi lần xuất (tên file có timestamp nên không bao giờ ghi đè).
  Future<void> exportToJson() async {
    final jsonString = await getAllDataAsJsonString();
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/monejour_backup.json');
    await file.writeAsString(jsonString);

    await _shareWithoutLock(
      [XFile(file.path)],
      subject: 'MoneJour Backup JSON',
    );
  }

  String _escapeCsvField(String? value) {
    if (value == null || value.isEmpty) return '';
    // Theo chuẩn RFC 4180, nếu chuỗi chứa dấu phẩy, ngoặc kép, hoặc xuống dòng, phải bao bằng ngoặc kép.
    // Các ngoặc kép bên trong chuỗi phải được nhân đôi ("").
    if (value.contains(',') || value.contains('"') || value.contains('\n') || value.contains('\r')) {
      final escapedQuotes = value.replaceAll('"', '""');
      return '"$escapedQuotes"';
    }
    return value;
  }

  /// Xuất dữ liệu ra file CSV được nén trong 1 file ZIP và share
  Future<void> exportToCsvZip() async {
    final expenses = await _db.expenses.where().findAll();
    final budgets = await _db.budgets.where().findAll();
    final fixedExpenses = await _db.fixedExpenses.where().findAll();
    final journals = await _db.journals.where().findAll();
    final categories = await _db.transactionCategorys.where().findAll();
    final wallets = await _db.wallets.where().findAll();
    final debts = await _db.debts.where().findAll();
    final goals = await _db.savingsGoals.where().findAll();

    // 1. Tạo CSV cho Expenses
    final expBuffer = StringBuffer();
    // Cột mới luôn thêm vào CUỐI để file cũ (ít cột hơn) vẫn đọc được
    expBuffer.writeln('ID,Amount,Category,Note,Date,IsIncome,CreatedAt,IsFixed,IsTransfer,Source,ReceiptImagePath,WalletKey,ToWalletKey,IsDebt,DebtID');
    for (final e in expenses) {
      final note = _escapeCsvField(e.note);
      final category = _escapeCsvField(e.category);
      final receipt = _escapeCsvField(e.receiptImagePath);
      expBuffer.writeln('${e.id},${e.amount},$category,$note,${e.date.toIso8601String()},${e.isIncome},${e.createdAt.toIso8601String()},${e.isFixed},${e.isTransfer},${e.source.index},$receipt,${_escapeCsvField(e.walletKey)},${_escapeCsvField(e.toWalletKey)},${e.isDebt},${e.debtId ?? ''}');
    }

    // 2. Tạo CSV cho Budgets
    final budBuffer = StringBuffer();
    budBuffer.writeln('ID,CategoryID,AmountLimit,Month,Year');
    for (final b in budgets) {
      final categoryId = _escapeCsvField(b.categoryId);
      budBuffer.writeln('${b.id},$categoryId,${b.amountLimit},${b.month},${b.year}');
    }

    // 3. Tạo CSV cho Fixed Expenses
    final fixBuffer = StringBuffer();
    fixBuffer.writeln('ID,Title,Amount,CategoryID,Note,CreatedAt,DueDay,Remind,WalletKey,LastHandledPeriod');
    for (final f in fixedExpenses) {
      final title = _escapeCsvField(f.title);
      final note = _escapeCsvField(f.note);
      final categoryId = _escapeCsvField(f.categoryId);
      fixBuffer.writeln('${f.id},$title,${f.amount},$categoryId,$note,${f.createdAt.toIso8601String()},${f.dueDay ?? ''},${f.remind},${_escapeCsvField(f.walletKey)},${f.lastHandledPeriod ?? ''}');
    }

    // 4. Tạo CSV cho Journals
    final jrnBuffer = StringBuffer();
    jrnBuffer.writeln('ID,Title,Content,Date,Mood');
    for (final j in journals) {
      final title = _escapeCsvField(j.title);
      final content = _escapeCsvField(j.content);
      jrnBuffer.writeln('${j.id},$title,$content,${j.date.toIso8601String()},${j.mood ?? ''}');
    }

    // 5. Tạo CSV cho Categories
    final catBuffer = StringBuffer();
    catBuffer.writeln('Key,Name,IconKey,ColorValue,IsIncome,SortOrder,IsDefault,IsHidden');
    for (final c in categories) {
      catBuffer.writeln('${_escapeCsvField(c.key)},${_escapeCsvField(c.name)},${_escapeCsvField(c.iconKey)},${c.colorValue},${c.isIncome},${c.sortOrder},${c.isDefault},${c.isHidden}');
    }

    // 6. Ví, vay nợ, mục tiêu
    final walBuffer = StringBuffer()
      ..writeln('Key,Name,IconKey,ColorValue,InitialBalance,SortOrder,IsDefault,IsArchived');
    for (final w in wallets) {
      walBuffer.writeln('${_escapeCsvField(w.key)},${_escapeCsvField(w.name)},${_escapeCsvField(w.iconKey)},${w.colorValue},${w.initialBalance},${w.sortOrder},${w.isDefault},${w.isArchived}');
    }
    final debtBuffer = StringBuffer()
      ..writeln('ID,PersonName,IsLending,Amount,Note,Date,DueDate,CreatedAt');
    for (final d in debts) {
      debtBuffer.writeln('${d.id},${_escapeCsvField(d.personName)},${d.isLending},${d.amount},${_escapeCsvField(d.note)},${d.date.toIso8601String()},${d.dueDate?.toIso8601String() ?? ''},${d.createdAt.toIso8601String()}');
    }
    final goalBuffer = StringBuffer()
      ..writeln('ID,Name,TargetAmount,IconKey,ColorValue,Deadline,CreatedAt,IsClosed,EntriesJson');
    for (final g in goals) {
      final entries = jsonEncode(goalToJson(g)['entries']);
      goalBuffer.writeln('${g.id},${_escapeCsvField(g.name)},${g.targetAmount},${_escapeCsvField(g.iconKey)},${g.colorValue},${g.deadline?.toIso8601String() ?? ''},${g.createdAt.toIso8601String()},${g.isClosed},${_escapeCsvField(entries)}');
    }

    // Tạo file zip
    final archive = Archive();
    final expBytes = utf8.encode(expBuffer.toString());
    final budBytes = utf8.encode(budBuffer.toString());
    final fixBytes = utf8.encode(fixBuffer.toString());
    final jrnBytes = utf8.encode(jrnBuffer.toString());

    archive.addFile(ArchiveFile('expenses.csv', expBytes.length, expBytes));
    archive.addFile(ArchiveFile('budgets.csv', budBytes.length, budBytes));
    archive.addFile(ArchiveFile('fixed_expenses.csv', fixBytes.length, fixBytes));
    archive.addFile(ArchiveFile('journals.csv', jrnBytes.length, jrnBytes));
    final catBytes = utf8.encode(catBuffer.toString());
    archive.addFile(ArchiveFile('categories.csv', catBytes.length, catBytes));
    for (final entry in {
      'wallets.csv': walBuffer,
      'debts.csv': debtBuffer,
      'savings_goals.csv': goalBuffer,
    }.entries) {
      final bytes = utf8.encode(entry.value.toString());
      archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
    }

    final zipData = ZipEncoder().encode(archive);
    
    final tempDir = await getTemporaryDirectory();
    final zipFile = File('${tempDir.path}/monejour_export.zip');
    await zipFile.writeAsBytes(zipData);

    await _shareWithoutLock(
      [XFile(zipFile.path)],
      subject: 'MoneJour Export CSV (Zip)',
      text: 'Dữ liệu các bảng đã được xuất dưới định dạng CSV.',
    );
  }

  /// Mở bảng chia sẻ mà không để app tự khóa khi bảng che màn hình.
  ///
  /// Trả cờ về trong `finally`: share lỗi mà cờ kẹt ở true thì app không bao
  /// giờ tự khóa nữa.
  Future<void> _shareWithoutLock(
    List<XFile> files, {
    String? subject,
    String? text,
  }) async {
    AuthWrapper.pauseLock = true;
    try {
      await Share.shareXFiles(files, subject: subject, text: text);
    } finally {
      AuthWrapper.pauseLock = false;
    }
  }
}
