import 'package:flutter/material.dart';

import '../../core/constants/categories.dart';
import '../../logic/category/category_cubit.dart';
import '../screens/categories/category_editor_sheet.dart';

/// Component chọn danh mục thu hoặc chi.
///
/// Hiển thị các danh mục dạng Wrap ChoiceChip, kèm chip "Thêm" để tạo danh
/// mục mới ngay tại chỗ (tạo xong thì chọn luôn).
/// Chip được chọn có nền và viền màu tương ứng của danh mục.
class CategoryPicker extends StatelessWidget {
  final String selectedCategoryId;
  final ValueChanged<String> onSelected;

  /// Hiện danh mục thu (true) hay chi (false).
  final bool isIncome;

  /// Cho phép tạo danh mục mới từ bộ chọn.
  final bool allowCreate;

  const CategoryPicker({
    super.key,
    required this.selectedCategoryId,
    required this.onSelected,
    this.isIncome = false,
    this.allowCreate = true,
  });

  @override
  Widget build(BuildContext context) {
    context.watchCategories();
    final theme = Theme.of(context);
    final categories = selectableCategories(
      isIncome: isIncome,
      keepId: selectedCategoryId,
    );

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ...categories.map((category) {
          final isSelected = category.id == selectedCategoryId;

          return ChoiceChip(
            label: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  category.icon,
                  size: 16,
                  color: isSelected
                      ? category.color
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(category.name),
              ],
            ),
            selected: isSelected,
            onSelected: (_) => onSelected(category.id),
            selectedColor: category.color.withValues(alpha: 0.15),
            backgroundColor: theme.colorScheme.surface,
            side: BorderSide(
              color: isSelected
                  ? category.color
                  : theme.colorScheme.outline.withValues(alpha: 0.5),
            ),
            labelStyle: TextStyle(
              color: isSelected
                  ? category.color
                  : theme.colorScheme.onSurfaceVariant,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              fontSize: 13,
            ),
            showCheckmark: false,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          );
        }),
        if (allowCreate)
          ActionChip(
            avatar: Icon(Icons.add, size: 16, color: theme.colorScheme.primary),
            label: const Text('Thêm'),
            labelStyle: TextStyle(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            backgroundColor: theme.colorScheme.surface,
            side: BorderSide(
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            onPressed: () async {
              final newId =
                  await showCategoryEditor(context, isIncome: isIncome);
              if (newId != null) onSelected(newId);
            },
          ),
      ],
    );
  }
}
