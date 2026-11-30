import 'package:flutter/material.dart';

import '../../core/constants/categories.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/models/fixed_expense.dart';
import '../../core/utils/recurrence.dart';
import '../../logic/category/category_cubit.dart';

/// Thẻ chi tiêu cố định — nhấn để thanh toán nhanh.
///
/// Thiết kế: card nhỏ gọn, nền hồng nhạt, icon danh mục + tiêu đề + số tiền.
class FixedExpenseCard extends StatelessWidget {
  final FixedExpense template;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double? width;

  const FixedExpenseCard({
    super.key,
    required this.template,
    required this.onTap,
    this.onLongPress,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    context.watchCategories();
    final category = getCategoryById(template.categoryId);
    final theme = Theme.of(context);
    final isPending =
        Recurrence.pendingPeriod(template, DateTime.now()) != null;

    return SizedBox(
      width: width ?? 170,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Icon ──
                // Nhãn hạn không đặt cạnh icon: trên Trang chủ 3 thẻ chia nhau
                // 1 hàng nên mỗi thẻ chỉ còn ~70–90dp bên trong, không đủ cho
                // icon + "Chờ xác nhận" → tràn. Nhãn nằm ở dòng riêng bên dưới.
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: category.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    category.icon,
                    color: category.color,
                    size: 20,
                  ),
                ),

                const Spacer(),

                // ── Tiêu đề ──
                Text(
                  template.title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),

                const SizedBox(height: 2),

                // ── Số tiền ──
                Text(
                  formatVND(template.amount),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.expenseRed,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),

                // ── Hạn ──
                if (template.dueDay != null) ...[
                  const SizedBox(height: 4),
                  _DueBadge(
                    text: isPending ? 'Chờ xác nhận' : 'Ngày ${template.dueDay}',
                    color: isPending ? AppTheme.expenseRed : theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DueBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _DueBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
