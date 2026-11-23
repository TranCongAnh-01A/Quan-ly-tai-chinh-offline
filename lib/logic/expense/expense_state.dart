import 'package:equatable/equatable.dart';

import '../../data/models/expense.dart';

/// Các trạng thái có thể có của ExpenseCubit.
///
/// Tại sao dùng sealed class thay enum:
///   - Mỗi state chứa data khác nhau (loading không cần list, loaded cần)
///   - Compiler bắt buộc xử lý tất cả cases trong switch
///   - Type-safe hơn so với dùng 1 class với nullable fields
sealed class ExpenseState extends Equatable {
  const ExpenseState();

  @override
  List<Object?> get props => [];
}

/// Đang tải dữ liệu lần đầu
class ExpenseLoading extends ExpenseState {
  const ExpenseLoading();
}

/// Đã tải xong — chứa danh sách chi tiêu + tổng hợp
class ExpenseLoaded extends ExpenseState {
  final List<Expense> expenses;

  /// Tổng chi / thu trong tháng đang xem (không tính chuyển tiền, vay nợ).
  final double totalExpense;
  final double totalIncome;

  /// Số dư từng ví (theo mã ví) tính tới hết tháng đang xem, đã cộng số dư
  /// ban đầu của ví.
  final Map<String, double> walletBalances;

  /// Tổng tài sản lúc đầu tháng đang xem.
  final double carriedOverBalance;
  final DateTime selectedMonth;

  const ExpenseLoaded({
    required this.expenses,
    required this.totalExpense,
    required this.totalIncome,
    required this.walletBalances,
    required this.carriedOverBalance,
    required this.selectedMonth,
  });

  double balanceOf(String walletKey) => walletBalances[walletKey] ?? 0;

  /// Tổng tài sản = tổng số dư mọi ví (kể cả ví đã đóng).
  double get balance =>
      walletBalances.values.fold(0.0, (sum, value) => sum + value);

  @override
  List<Object?> get props => [
        expenses,
        totalExpense,
        totalIncome,
        walletBalances,
        carriedOverBalance,
        selectedMonth,
      ];
}

/// Lỗi xảy ra khi truy vấn database
class ExpenseError extends ExpenseState {
  final String message;

  const ExpenseError(this.message);

  @override
  List<Object?> get props => [message];
}
