import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/categories.dart';
import '../../../../core/constants/wallets.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/quick_entry_parser.dart';
import '../../../../core/utils/vietnamese_text.dart';
import '../../../../data/models/expense.dart';
import '../../../../logic/budget/budget_cubit.dart';
import '../../../../logic/expense/expense_cubit.dart';
import '../../../../logic/expense/expense_state.dart';
import '../../../widgets/budget_warning_dialog.dart';
import '../../expense/add_expense_screen.dart';

/// Ô nhập nhanh trên Trang chủ: gõ "cafe 35k hôm qua" rồi Enter là lưu.
///
/// Xem trước kết quả phân tích ngay khi gõ để người dùng biết app hiểu đúng
/// chưa; lưu xong có nút Hoàn tác.
class QuickAddBar extends StatefulWidget {
  const QuickAddBar({super.key});

  @override
  State<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<QuickAddBar> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  QuickEntry? _preview;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Ghi chú → danh mục từ các giao dịch đã có, để lần sau gõ "Highlands"
  /// tự vào đúng danh mục người dùng hay chọn.
  Map<String, String> _learned() {
    final state = context.read<ExpenseCubit>().state;
    if (state is! ExpenseLoaded) return const {};
    final map = <String, String>{};
    // Cũ → mới để giao dịch mới nhất thắng
    for (final e in state.expenses.reversed) {
      if (!e.countsAsIncomeOrExpense) continue;
      final note = e.note;
      if (note == null || note.trim().isEmpty) continue;
      map[normalizeForMatch(note)] = e.category;
    }
    return map;
  }

  QuickEntry _parse(String text) =>
      QuickEntryParser.parse(text, learnedCategories: _learned());

  void _onChanged(String text) {
    setState(() => _preview = text.trim().isEmpty ? null : _parse(text));
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final entry = _parse(text);
    if (!entry.isComplete) {
      // Thiếu số tiền → mở form đầy đủ thay vì báo lỗi
      _openDetail(entry);
      return;
    }

    final cubit = context.read<ExpenseCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final walletKey = entry.walletKey ?? defaultWalletKey();
    final category = entry.categoryId ??
        (entry.isIncome ? defaultIncomeCategoryId : fallbackExpenseCategoryId);
    final now = DateTime.now();
    final date = DateTime(entry.date.year, entry.date.month, entry.date.day,
        now.hour, now.minute);

    // Cảnh báo hạn mức giống hệt form thêm giao dịch (chỉ khoản chi)
    if (!entry.isIncome) {
      final warning = await context.read<BudgetCubit>().checkBudgetWarning(
            category,
            entry.amount!,
            date: date,
          );
      if (warning != null) {
        if (!mounted) return;
        final proceed = await confirmBudgetWarning(
          context,
          warning: warning,
          categoryId: category,
          date: date,
        );
        // Hủy thì giữ nguyên chữ trong ô để người dùng sửa lại
        if (!proceed) return;
      }
    }

    final id = await cubit.addExpense(
      amount: entry.amount!,
      category: category,
      isIncome: entry.isIncome,
      date: date,
      walletKey: walletKey,
      source: walletKey == cashWalletKey
          ? FundingSource.cash
          : FundingSource.bank,
      note: entry.note.isEmpty ? null : entry.note,
    );

    _controller.clear();
    setState(() => _preview = null);

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      content: Text(
        '${entry.isIncome ? '+' : '−'}${formatVND(entry.amount!)} · '
        '${getCategoryById(category).name} · ${getWalletByKey(walletKey).name}',
      ),
      action: SnackBarAction(
        label: 'Hoàn tác',
        onPressed: () => cubit.deleteExpense(id),
      ),
    ));
  }

  void _openDetail(QuickEntry entry) {
    final cubit = context.read<ExpenseCubit>();
    _controller.clear();
    setState(() => _preview = null);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: AddExpenseScreen(prefill: entry),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _preview;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            focusNode: _focus,
            onChanged: _onChanged,
            onSubmitted: (_) => _submit(),
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Nhập nhanh: cafe 35k, lương 15tr ck…',
              prefixIcon: const Icon(Icons.bolt),
              suffixIcon: preview == null
                  ? null
                  : IconButton(
                      tooltip: 'Lưu',
                      icon: const Icon(Icons.send),
                      onPressed: _submit,
                    ),
              filled: true,
              fillColor: theme.colorScheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: theme.colorScheme.outline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: theme.colorScheme.outline),
              ),
            ),
          ),
          if (preview != null) _Preview(entry: preview, onEdit: () => _openDetail(preview)),
        ],
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  final QuickEntry entry;
  final VoidCallback onEdit;

  const _Preview({required this.entry, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final category = entry.categoryId == null
        ? null
        : getCategoryById(entry.categoryId!);
    final wallet = getWalletByKey(entry.walletKey ?? defaultWalletKey());
    final today = dateOnly(DateTime.now());
    final dayLabel = entry.date == today
        ? 'Hôm nay'
        : (entry.date == today.subtract(const Duration(days: 1))
            ? 'Hôm qua'
            : formatDateShort(entry.date));

    Widget chip(IconData icon, String text, {Color? color}) => Chip(
          visualDensity: VisualDensity.compact,
          avatar: Icon(icon, size: 16, color: color),
          label: Text(text),
        );

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          chip(
            entry.isIncome ? Icons.south_west : Icons.north_east,
            entry.amount == null ? 'Chưa có số tiền' : formatVND(entry.amount!),
            color: entry.amount == null
                ? theme.colorScheme.error
                : (entry.isIncome ? AppTheme.incomeGreen : AppTheme.expenseRed),
          ),
          chip(
            category?.icon ?? Icons.help_outline,
            category?.name ??
                (entry.isIncome ? 'Thu nhập' : 'Khác'),
            color: category?.color,
          ),
          chip(Icons.event, dayLabel),
          chip(wallet.icon, wallet.name, color: wallet.color),
          TextButton(onPressed: onEdit, child: const Text('Sửa chi tiết')),
        ],
      ),
    );
  }
}
