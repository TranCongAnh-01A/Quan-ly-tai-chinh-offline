import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/categories.dart';
import '../../../../core/constants/wallets.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/currency_input_formatter.dart';
import '../../../../core/utils/recurrence.dart';
import '../../../../data/models/fixed_expense.dart';
import '../../../../logic/fixed_expense/fixed_expense_cubit.dart';
import '../../../widgets/wallet_picker.dart';

/// Sheet xác nhận đã trả 1 khoản cố định.
///
/// Khoản lặp hằng tháng: xác nhận cho kỳ chưa xử lý cũ nhất (trả sớm trước
/// hạn cũng tính vào kỳ đó), hoặc bỏ qua kỳ đó.
Future<void> showConfirmPaymentSheet(
  BuildContext context,
  FixedExpense template,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => BlocProvider.value(
      value: context.read<FixedExpenseCubit>(),
      child: ConfirmPaymentSheet(template: template),
    ),
  );
}

class ConfirmPaymentSheet extends StatefulWidget {
  final FixedExpense template;

  const ConfirmPaymentSheet({super.key, required this.template});

  @override
  State<ConfirmPaymentSheet> createState() => _ConfirmPaymentSheetState();
}

class _ConfirmPaymentSheetState extends State<ConfirmPaymentSheet> {
  final _amountController = TextEditingController();
  late String _walletKey;
  bool _amountError = false;
  bool _busy = false;

  FixedExpense get t => widget.template;

  /// Kỳ đang trả — null với khoản không lặp.
  int? get _period =>
      t.dueDay == null ? null : Recurrence.firstUnhandledPeriod(t);

  @override
  void initState() {
    super.initState();
    _amountController.text = formatVndInput(t.amount);
    final preferred = t.walletKey;
    _walletKey = preferred != null &&
            WalletRegistry.active.any((w) => w.key == preferred)
        ? preferred
        : defaultWalletKey();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final amount = parseVndInput(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _amountError = true);
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    await context.read<FixedExpenseCubit>().confirmFixedExpense(
          t,
          walletKey: _walletKey,
          period: _period,
          amount: amount,
        );
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text(
        'Đã ghi nhận ${formatVND(amount)} từ ${getWalletByKey(_walletKey).name}',
      ),
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppTheme.incomeGreen,
    ));
  }

  Future<void> _skip() async {
    final period = _period;
    if (period == null) return;
    setState(() => _busy = true);
    await context.read<FixedExpenseCubit>().skipPeriod(t, period);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final category = getCategoryById(t.categoryId);
    final period = _period;
    final due = period == null ? null : Recurrence.dueDate(t.dueDay!, period);
    final overdue = period == null
        ? 0
        : Recurrence.pendingCount(t, DateTime.now());

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: category.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(category.icon, color: category.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Khoản cố định',
                          style: theme.textTheme.bodySmall),
                      Text(t.title,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            if (period != null) ...[
              const SizedBox(height: 12),
              Text(
                '${Recurrence.label(period)} · hạn ${due!.day}/${due.month}'
                '${overdue > 1 ? ' · còn $overdue kỳ chưa xử lý' : ''}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: overdue > 0
                      ? AppTheme.expenseRed
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                CurrencyInputFormatter(),
              ],
              onChanged: (_) {
                if (_amountError) setState(() => _amountError = false);
              },
              decoration: InputDecoration(
                labelText: 'Số tiền thực trả',
                helperText: 'Sửa nếu kỳ này khác số mặc định',
                errorText: _amountError ? 'Nhập số tiền' : null,
                suffixText: '₫',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Trả từ ví',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            WalletPicker(
              selectedKey: _walletKey,
              onSelected: (k) => setState(() => _walletKey = k),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busy ? null : _confirm,
              icon: const Icon(Icons.check),
              label: const Text('Xác nhận đã trả'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: AppTheme.actionGreen,
              ),
            ),
            if (period != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : _skip,
                child: Text('Bỏ qua ${Recurrence.label(period).toLowerCase()}'
                    ' (không trừ tiền)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
