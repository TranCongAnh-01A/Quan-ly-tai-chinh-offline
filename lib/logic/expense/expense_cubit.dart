import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/utils/receipt_storage.dart';
import '../../data/models/expense.dart';
import '../../core/constants/wallets.dart';
import '../../core/utils/wallet_balance.dart';
import '../../data/repositories/expense_repository.dart';
import '../../data/repositories/wallet_repository.dart';
import 'expense_state.dart';

/// Cubit quản lý state cho tính năng Chi tiêu.
///
/// Luồng hoạt động:
///   1. loadMonth() → query Isar theo tháng → emit ExpenseLoaded
///   2. add/update/delete → ghi Isar → tự động reload
///   3. watchChanges() → stream Isar → auto-refresh khi data thay đổi
class ExpenseCubit extends Cubit<ExpenseState> {
  final ExpenseRepository _repository;
  final WalletRepository? _walletRepository;
  StreamSubscription? _watchSubscription;
  StreamSubscription? _walletWatch;

  /// Tháng đang hiển thị (mặc định = tháng hiện tại)
  DateTime _selectedMonth = DateTime.now();

  /// [walletRepository] null (trong test) thì lấy danh sách ví từ
  /// WalletRegistry và không theo dõi thay đổi ví.
  ExpenseCubit({
    ExpenseRepository? repository,
    WalletRepository? walletRepository,
  })  : _repository = repository ?? ExpenseRepository(),
        _walletRepository = walletRepository,
        super(const ExpenseLoading()) {
    // Bắt đầu theo dõi thay đổi từ Isar
    _watchSubscription = _repository.watchChanges().listen((_) {
      _reload();
    });
    // Đổi số dư ban đầu của ví thì số dư cũng phải tính lại
    _walletWatch = _walletRepository?.watchChanges().listen((_) {
      _reload();
    });
  }

  Future<List<WalletInfo>> _loadWallets() async =>
      _walletRepository != null
          ? await _walletRepository.getAll()
          : WalletRegistry.all;

  /// Tải chi tiêu theo tháng được chọn.
  Future<void> loadMonth([DateTime? month]) async {
    try {
      if (month != null) _selectedMonth = month;

      final start = DateTime(_selectedMonth.year, _selectedMonth.month, 1);
      final end = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0, 23, 59, 59, 999, 999);

      // Dùng Unix epoch (1970) làm mốc — đảm bảo lấy được mọi giao dịch cũ
      final pastStart = DateTime(1970);

      // Một truy vấn duy nhất cho toàn bộ lịch sử tới hết tháng đang xem, rồi
      // duyệt 1 lượt tính mọi con số. Trước đây chỗ này chạy 6 truy vấn (2 lần
      // quét toàn bộ lịch sử + 4 truy vấn tổng), lặp lại sau MỖI lần ghi DB.
      final allUpToEnd = await _repository.getByDateRange(pastStart, end);
      final wallets = await _loadWallets();

      final expenses = <Expense>[];
      double totalExpense = 0;
      double totalIncome = 0;
      double carriedOver =
          wallets.fold(0.0, (sum, w) => sum + w.initialBalance);

      for (final e in allUpToEnd) {
        // Query đã giới hạn <= end, nên chỉ cần so với mốc đầu tháng
        final isInSelectedMonth = !e.date.isBefore(start);
        if (isInSelectedMonth) expenses.add(e);

        // Chuyển tiền nội bộ: đổi chỗ giữa 2 ví, tổng tài sản không đổi
        if (e.isTransfer) continue;

        final signedAmount = e.isIncome ? e.amount : -e.amount;
        if (!isInSelectedMonth) {
          carriedOver += signedAmount;
          continue;
        }

        // Vay/trả nợ làm đổi số dư nhưng không phải thu hay chi
        if (e.isDebt) continue;

        if (e.isIncome) {
          totalIncome += e.amount;
        } else {
          totalExpense += e.amount;
        }
      }

      final balances = computeWalletBalances(allUpToEnd, wallets);

      emit(ExpenseLoaded(
        expenses: expenses,
        totalExpense: totalExpense,
        totalIncome: totalIncome,
        walletBalances: balances,
        carriedOverBalance: carriedOver,
        selectedMonth: _selectedMonth,
      ));
    } catch (e) {
      emit(ExpenseError('Lỗi tải dữ liệu: $e'));
    }
  }

  /// Chuyển sang tháng trước.
  Future<void> previousMonth() async {
    final prev = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
    await loadMonth(prev);
  }

  /// Chuyển sang tháng sau.
  Future<void> nextMonth() async {
    final next = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
    await loadMonth(next);
  }

  /// Thêm khoản chi tiêu/thu nhập mới, trả về id.
  Future<int> addExpense({
    required double amount,
    required String category,
    required DateTime date,
    required bool isIncome,
    bool isTransfer = false,
    FundingSource source = FundingSource.cash,
    String? walletKey,
    String? toWalletKey,
    String? receiptImagePath,
    String? note,
  }) async {
    final expense = Expense()
      ..amount = amount
      ..category = category
      ..date = date
      ..isIncome = isIncome
      ..isTransfer = isTransfer
      ..source = source
      ..walletKey = walletKey
      ..toWalletKey = isTransfer ? toWalletKey : null
      ..receiptImagePath = receiptImagePath
      ..note = note
      ..createdAt = DateTime.now();

    // Không cần emit thủ công — watchChanges() sẽ trigger _reload()
    return _repository.add(expense);
  }

  /// Cập nhật khoản chi tiêu đã tồn tại.
  Future<void> updateExpense(Expense expense) async {
    await _repository.update(expense);
  }

  /// Xóa khoản chi tiêu theo ID.
  ///
  /// Xóa kèm ảnh hóa đơn đính kèm — nếu không, file ảnh ở lại thư mục
  /// documents vĩnh viễn mà không giao dịch nào tham chiếu tới.
  Future<void> deleteExpense(int id) async {
    final existing = await _repository.getById(id);

    await _repository.delete(id);

    if (existing?.receiptImagePath != null) {
      await ReceiptStorage.delete(existing!.receiptImagePath);
    }
  }

  /// Reload nội bộ — gọi bởi Isar watcher khi data thay đổi.
  Future<void> _reload() async {
    await loadMonth();
  }

  @override
  Future<void> close() {
    _watchSubscription?.cancel();
    _walletWatch?.cancel();
    return super.close();
  }
}
