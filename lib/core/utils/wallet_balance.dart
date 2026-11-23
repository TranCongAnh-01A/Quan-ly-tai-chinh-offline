import '../../data/models/expense.dart';
import '../constants/wallets.dart';

/// Số dư từng ví = số dư ban đầu + mọi dòng tiền vào/ra của ví.
///
/// Thu/chi/vay nợ đổi số dư 1 ví; chuyển tiền trừ ví nguồn, cộng ví đích.
Map<String, double> computeWalletBalances(
  Iterable<Expense> expenses,
  Iterable<WalletInfo> wallets,
) {
  final balances = <String, double>{
    for (final w in wallets) w.key: w.initialBalance,
  };

  void move(String key, double delta) =>
      balances[key] = (balances[key] ?? 0) + delta;

  for (final e in expenses) {
    if (e.isTransfer) {
      move(e.effectiveWalletKey, -e.amount);
      move(e.effectiveToWalletKey!, e.amount);
    } else {
      move(e.effectiveWalletKey, e.isIncome ? e.amount : -e.amount);
    }
  }
  return balances;
}
