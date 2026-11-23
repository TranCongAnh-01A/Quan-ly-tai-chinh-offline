import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../logic/debt/debt_cubit.dart';
import '../../../../logic/savings_goal/savings_goal_cubit.dart';
import '../../debts/debt_screens.dart';
import '../../goals/goal_screens.dart';

/// 2 lối tắt trên Trang chủ: Vay / nợ và Mục tiêu tiết kiệm.
class PlanningShortcuts extends StatelessWidget {
  const PlanningShortcuts({super.key});

  @override
  Widget build(BuildContext context) {
    final debts = context.watch<DebtCubit>().state;
    final goals = context.watch<SavingsGoalCubit>().state;

    final debtLine = (debts.totalOwedToMe == 0 && debts.totalIOwe == 0)
        ? 'Chưa có khoản nào'
        : [
            if (debts.totalOwedToMe > 0)
              'Được nợ ${formatVND(debts.totalOwedToMe)}',
            if (debts.totalIOwe > 0) 'Nợ ${formatVND(debts.totalIOwe)}',
          ].join('\n');

    final goalLine = goals.active.isEmpty
        ? 'Đặt mục tiêu đầu tiên'
        : '${goals.active.length} mục tiêu · '
            '${goals.totalTarget <= 0 ? 0 : (goals.totalSaved / goals.totalTarget * 100).round()}%';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Row(
        children: [
          Expanded(
            child: _ShortcutCard(
              icon: Icons.handshake_outlined,
              color: AppTheme.expenseRed,
              title: 'Vay / nợ',
              subtitle: debtLine,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DebtListScreen()),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ShortcutCard(
              icon: Icons.savings_outlined,
              color: AppTheme.incomeGreen,
              title: 'Mục tiêu',
              subtitle: goalLine,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const GoalListScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ShortcutCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 8),
              Text(title,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
