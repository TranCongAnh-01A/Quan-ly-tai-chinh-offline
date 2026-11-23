import 'package:flutter/material.dart';

import '../../core/constants/categories.dart';
import '../../core/theme/app_theme.dart';
import '../../logic/budget/budget_state.dart';

/// Hỏi người dùng có muốn lưu khoản chi làm danh mục sắp/đã vượt hạn mức.
///
/// Dùng chung cho form thêm giao dịch và ô nhập nhanh, để 2 đường thêm
/// giao dịch cảnh báo giống hệt nhau. Trả về true nếu người dùng vẫn lưu.
Future<bool> confirmBudgetWarning(
  BuildContext context, {
  required BudgetProgress warning,
  required String categoryId,
  required DateTime date,
}) async {
  final exceeded = warning.status == BudgetStatus.exceeded;
  final color = exceeded ? AppTheme.dangerRed : Colors.orange;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(
        exceeded ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
        color: color,
        size: 40,
      ),
      title: Text(exceeded ? 'Vượt hạn mức!' : 'Sắp vượt hạn mức'),
      content: Text(
        'Danh mục "${getCategoryById(categoryId).name}" sẽ đạt '
        '${warning.percentage}% hạn mức tháng ${date.month}/${date.year}.\n'
        'Bạn có chắc chắn muốn lưu giao dịch này?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: FilledButton.styleFrom(backgroundColor: color),
          child: const Text('Vẫn lưu'),
        ),
      ],
    ),
  );
  return result == true;
}
