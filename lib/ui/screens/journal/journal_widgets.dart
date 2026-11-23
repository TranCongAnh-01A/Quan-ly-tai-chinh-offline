import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/categories.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/mood.dart';
import '../../../data/models/expense.dart';
import '../../../data/repositories/expense_repository.dart';
import '../../../logic/category/category_cubit.dart';
import '../../../logic/expense/expense_cubit.dart';
import '../../../logic/expense/expense_state.dart';

/// Hàng 5 biểu tượng cảm xúc. Bấm lại cảm xúc đang chọn để bỏ chọn.
class MoodPicker extends StatelessWidget {
  final int? value;
  final ValueChanged<int?> onChanged;

  const MoodPicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final m in moods)
          Tooltip(
            message: m.label,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => onChanged(m.value == value ? null : m.value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: m.value == value
                      ? theme.colorScheme.primary.withValues(alpha: 0.15)
                      : Colors.transparent,
                  border: Border.all(
                    color: m.value == value
                        ? theme.colorScheme.primary
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Text(
                  m.emoji,
                  style: TextStyle(
                    fontSize: 26,
                    color: value == null || m.value == value
                        ? null
                        : Colors.black.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Khung "Chi tiêu ngày này" trong trình soạn ghi chú: đặt cảm xúc cạnh
/// tiền đã tiêu để người dùng tự nhìn ra mối liên hệ.
class DaySpendingPanel extends StatefulWidget {
  final DateTime day;

  const DaySpendingPanel({super.key, required this.day});

  @override
  State<DaySpendingPanel> createState() => _DaySpendingPanelState();
}

class _DaySpendingPanelState extends State<DaySpendingPanel> {
  late Future<List<Expense>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Expense>> _load() {
    final d = widget.day;
    return ExpenseRepository().getByDateRange(
      DateTime(d.year, d.month, d.day),
      DateTime(d.year, d.month, d.day, 23, 59, 59, 999),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watchCategories();
    final theme = Theme.of(context);

    return BlocListener<ExpenseCubit, ExpenseState>(
      // Thêm/xóa giao dịch trong lúc mở ghi chú → tải lại
      listener: (_, __) => setState(() => _future = _load()),
      child: FutureBuilder<List<Expense>>(
        future: _future,
        builder: (context, snap) {
          final all = (snap.data ?? const <Expense>[])
              .where((e) => e.countsAsIncomeOrExpense)
              .toList();
          final spent = all
              .where((e) => !e.isIncome)
              .fold<double>(0, (s, e) => s + e.amount);

          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.receipt_long,
                        size: 18, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Chi tiêu ngày này',
                          style: theme.textTheme.titleSmall),
                    ),
                    Text(
                      formatVND(spent),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppTheme.expenseRed,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (snap.connectionState == ConnectionState.done && all.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Không có giao dịch nào.',
                        style: theme.textTheme.bodySmall),
                  ),
                for (final e in all.take(6))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Icon(getCategoryById(e.category).icon,
                            size: 16, color: getCategoryById(e.category).color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            e.note?.isNotEmpty == true
                                ? e.note!
                                : getCategoryById(e.category).name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        Text(
                          '${e.isIncome ? '+' : '−'}${formatVND(e.amount)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: e.isIncome
                                ? AppTheme.incomeGreen
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (all.length > 6)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('và ${all.length - 6} giao dịch khác',
                        style: theme.textTheme.bodySmall),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Thẻ nhận xét tâm trạng ↔ chi tiêu ở đầu màn Ghi chú.
class MoodInsightCard extends StatelessWidget {
  final MoodInsight insight;

  const MoodInsightCard({super.key, required this.insight});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = insight.message;
    if (message == null) return const SizedBox.shrink();
    return Card(
      elevation: 0,
      color: theme.colorScheme.primary.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('💡', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(message, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  Text(
                    '😞🙁 ${insight.lowDays} ngày · TB ${formatVND(insight.lowAvg)}/ngày   '
                    '🙂😄 ${insight.highDays} ngày · TB ${formatVND(insight.highAvg)}/ngày',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
