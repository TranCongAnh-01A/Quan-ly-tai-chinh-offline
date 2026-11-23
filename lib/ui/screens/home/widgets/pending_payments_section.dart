import 'package:flutter/material.dart';

import '../../../../core/constants/categories.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/recurrence.dart';
import '../../../../data/models/fixed_expense.dart';
import '../../../../logic/category/category_cubit.dart';
import 'confirm_payment_sheet.dart';

/// Khối "Chờ xác nhận" trên Trang chủ: khoản cố định đã tới hạn nhưng chưa
/// được xác nhận. Tiền CHƯA bị trừ cho tới khi người dùng bấm xác nhận.
class PendingPaymentsSection extends StatelessWidget {
  final List<FixedExpense> pending;

  const PendingPaymentsSection({super.key, required this.pending});

  @override
  Widget build(BuildContext context) {
    context.watchCategories();
    final theme = Theme.of(context);
    final now = DateTime.now();

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      decoration: BoxDecoration(
        color: AppTheme.expenseRed.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.expenseRed.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_active_outlined,
                  size: 20, color: AppTheme.expenseRed),
              const SizedBox(width: 8),
              Text(
                'Chờ xác nhận (${pending.length})',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Đã tới hạn, chưa trừ tiền. Bấm để xác nhận đã trả.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          for (final t in pending) _PendingTile(template: t, now: now),
        ],
      ),
    );
  }
}

class _PendingTile extends StatelessWidget {
  final FixedExpense template;
  final DateTime now;

  const _PendingTile({required this.template, required this.now});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final category = getCategoryById(template.categoryId);
    final period = Recurrence.pendingPeriod(template, now)!;
    final due = Recurrence.dueDate(template.dueDay!, period);
    final count = Recurrence.pendingCount(template, now);
    final today = DateTime(now.year, now.month, now.day);
    final daysLate = today.difference(due).inDays;

    final status = [
      daysLate == 0 ? 'Hạn hôm nay' : 'Quá hạn $daysLate ngày',
      if (count > 1) '$count kỳ chưa xử lý',
    ].join(' · ');

    return ListTile(
      contentPadding: const EdgeInsets.only(right: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: category.color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(category.icon, color: category.color, size: 20),
      ),
      title: Text(template.title,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${formatVND(template.amount)} · $status',
        style: theme.textTheme.bodySmall?.copyWith(
          color: daysLate > 0
              ? AppTheme.expenseRed
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: FilledButton.tonal(
        onPressed: () => showConfirmPaymentSheet(context, template),
        child: const Text('Xác nhận'),
      ),
      onTap: () => showConfirmPaymentSheet(context, template),
    );
  }
}
