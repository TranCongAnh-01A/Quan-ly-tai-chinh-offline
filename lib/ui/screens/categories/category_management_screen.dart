import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/categories.dart';
import '../../../logic/category/category_cubit.dart';
import 'category_editor_sheet.dart';

/// Thẻ trong màn Cài đặt dẫn tới màn quản lý danh mục.
class CategoriesSettingsCard extends StatelessWidget {
  const CategoriesSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = context.select<CategoryCubit, int>(
      (cubit) => cubit.state.categories.length,
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: ListTile(
        leading: Icon(Icons.category_rounded, color: theme.colorScheme.primary),
        title: Text(
          'Danh mục thu chi',
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(
          '$count danh mục · thêm, sửa, ẩn, sắp xếp',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CategoryManagementScreen()),
        ),
      ),
    );
  }
}

/// Màn quản lý danh mục: 2 tab Chi tiêu / Thu nhập.
class CategoryManagementScreen extends StatelessWidget {
  const CategoryManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Builder(builder: (context) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Danh mục'),
            bottom: const TabBar(
              tabs: [Tab(text: 'Chi tiêu'), Tab(text: 'Thu nhập')],
            ),
          ),
          body: const TabBarView(
            children: [
              _CategoryList(isIncome: false),
              _CategoryList(isIncome: true),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () {
              final isIncome = DefaultTabController.of(context).index == 1;
              showCategoryEditor(context, isIncome: isIncome);
            },
            icon: const Icon(Icons.add),
            label: const Text('Thêm danh mục'),
          ),
        );
      }),
    );
  }
}

enum _CategoryAction { edit, toggleHidden, delete }

class _CategoryList extends StatelessWidget {
  final bool isIncome;

  const _CategoryList({required this.isIncome});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<CategoryCubit>().state;
    final categories = state.ofType(isIncome: isIncome);

    if (categories.isEmpty) {
      return Center(
        child: Text(
          'Chưa có danh mục nào',
          style: theme.textTheme.bodyMedium,
        ),
      );
    }

    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      itemCount: categories.length,
      // Đã có tay kéo riêng ở cuối mỗi dòng
      buildDefaultDragHandles: false,
      onReorder: (oldIndex, newIndex) {
        // ReorderableListView báo newIndex tính cả chỗ của item đang kéo
        if (newIndex > oldIndex) newIndex -= 1;
        context.read<CategoryCubit>().reorderWithinType(
              isIncome: isIncome,
              oldIndex: oldIndex,
              newIndex: newIndex,
            );
      },
      itemBuilder: (context, index) {
        final category = categories[index];
        return _CategoryTile(
          key: ValueKey(category.id),
          category: category,
          index: index,
        );
      },
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final ExpenseCategory category;
  final int index;

  const _CategoryTile({
    super.key,
    required this.category,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canHide = !protectedCategoryIds.contains(category.id);

    return Opacity(
      opacity: category.isHidden ? 0.55 : 1,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 12, right: 4),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: category.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(category.icon, color: category.color, size: 22),
          ),
          title: Text(category.name),
          subtitle: Text(
            [
              if (category.isDefault) 'Mặc định',
              if (category.isHidden) 'Đang ẩn',
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          onTap: () => showCategoryEditor(
            context,
            isIncome: category.isIncome,
            edit: category,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PopupMenuButton<_CategoryAction>(
                tooltip: 'Tùy chọn',
                onSelected: (action) => _onAction(context, action),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _CategoryAction.edit,
                    child: Text('Sửa'),
                  ),
                  if (canHide)
                    PopupMenuItem(
                      value: _CategoryAction.toggleHidden,
                      child: Text(category.isHidden ? 'Hiện lại' : 'Ẩn'),
                    ),
                  if (!category.isDefault)
                    PopupMenuItem(
                      value: _CategoryAction.delete,
                      child: Text(
                        'Xóa',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                ],
              ),
              ReorderableDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.drag_handle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onAction(BuildContext context, _CategoryAction action) async {
    final cubit = context.read<CategoryCubit>();
    switch (action) {
      case _CategoryAction.edit:
        await showCategoryEditor(
          context,
          isIncome: category.isIncome,
          edit: category,
        );
      case _CategoryAction.toggleHidden:
        await cubit.setHidden(category.id, !category.isHidden);
      case _CategoryAction.delete:
        await _confirmDelete(context, cubit);
    }
  }

  Future<void> _confirmDelete(BuildContext context, CategoryCubit cubit) async {
    final usage = await cubit.usageOf(category.id);
    if (!context.mounted) return;

    final target = getCategoryById(
      category.isIncome ? defaultIncomeCategoryId : fallbackExpenseCategoryId,
    ).name;

    final details = <String>[
      if (usage.expenses > 0)
        '${usage.expenses} giao dịch sẽ chuyển sang "$target".',
      if (usage.fixedExpenses > 0)
        '${usage.fixedExpenses} khoản cố định sẽ chuyển sang "$target".',
      if (usage.budgets > 0) '${usage.budgets} hạn mức sẽ bị xóa.',
    ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Xóa "${category.name}"?'),
        content: Text(
          details.isEmpty
              ? 'Danh mục này chưa được dùng ở đâu.'
              : '${details.join('\n')}\n\nKhông thể hoàn tác. '
                  'Nếu chỉ muốn bỏ khỏi bộ chọn, hãy dùng "Ẩn".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await cubit.delete(category.id);
  }
}
