import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/categories.dart';
import '../../../logic/category/category_cubit.dart';

/// Mở sheet tạo (hoặc sửa nếu có [edit]) danh mục.
///
/// Trả về mã danh mục vừa tạo/sửa, null nếu người dùng đóng sheet.
Future<String?> showCategoryEditor(
  BuildContext context, {
  required bool isIncome,
  ExpenseCategory? edit,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => BlocProvider.value(
      value: context.read<CategoryCubit>(),
      child: CategoryEditorSheet(isIncome: isIncome, edit: edit),
    ),
  );
}

class CategoryEditorSheet extends StatefulWidget {
  final bool isIncome;
  final ExpenseCategory? edit;

  const CategoryEditorSheet({super.key, required this.isIncome, this.edit});

  @override
  State<CategoryEditorSheet> createState() => _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends State<CategoryEditorSheet> {
  static const int maxNameLength = 30;

  final _nameController = TextEditingController();
  late String _iconKey;
  late Color _color;
  String? _nameError;
  bool _isSaving = false;

  bool get _isEdit => widget.edit != null;

  @override
  void initState() {
    super.initState();
    final edit = widget.edit;
    if (edit != null) {
      _nameController.text = edit.name;
      _iconKey = edit.iconKey;
      _color = edit.color;
    } else {
      _iconKey = widget.isIncome ? 'salary' : 'food';
      _color =
          widget.isIncome ? categoryColorOptions[5] : categoryColorOptions[7];
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cubit = context.read<CategoryCubit>();
    final name = _nameController.text.trim();

    String? error;
    if (name.isEmpty) {
      error = 'Nhập tên danh mục';
    } else if (cubit.isNameTaken(
      name,
      isIncome: widget.isIncome,
      exceptId: widget.edit?.id,
    )) {
      error = 'Đã có danh mục tên này';
    }
    if (error != null) {
      setState(() => _nameError = error);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final String id;
      if (_isEdit) {
        id = widget.edit!.id;
        await cubit.edit(
          id,
          name: name,
          iconKey: _iconKey,
          colorValue: _color.toARGB32(),
        );
      } else {
        id = await cubit.add(
          name: name,
          iconKey: _iconKey,
          colorValue: _color.toARGB32(),
          isIncome: widget.isIncome,
        );
      }
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được danh mục: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    // Nút lưu ghim ở đáy, ngoài vùng cuộn: lưới icon khá cao, để chung thì
    // lúc bàn phím mở người dùng phải cuộn mới thấy nút.
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outline.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _isEdit
                        ? 'Sửa danh mục'
                        : (widget.isIncome
                            ? 'Danh mục thu mới'
                            : 'Danh mục chi mới'),
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),

                  // ── Xem trước + tên ──
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: _color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child:
                            Icon(iconForKey(_iconKey), color: _color, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _nameController,
                          autofocus: !_isEdit,
                          maxLength: maxNameLength,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            labelText: 'Tên danh mục',
                            errorText: _nameError,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onChanged: (_) {
                            if (_nameError != null) {
                              setState(() => _nameError = null);
                            }
                          },
                          onSubmitted: (_) => _save(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ── Màu ──
                  Text('Màu',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: categoryColorOptions.map((color) {
                      final selected = color.toARGB32() == _color.toARGB32();
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: 'Màu',
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => setState(() => _color = color),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? theme.colorScheme.onSurface
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                            child: selected
                                ? const Icon(Icons.check,
                                    size: 18, color: Colors.white)
                                : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // ── Icon ──
                  Text('Biểu tượng',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 7,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    children: categoryIconOptions.entries.map((entry) {
                      final selected = entry.key == _iconKey;
                      return Semantics(
                        button: true,
                        selected: selected,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => _iconKey = entry.key),
                          child: Container(
                            decoration: BoxDecoration(
                              color: selected
                                  ? _color.withValues(alpha: 0.18)
                                  : theme.colorScheme.surfaceContainerHighest
                                      .withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected ? _color : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Icon(
                              entry.value,
                              size: 22,
                              color: selected
                                  ? _color
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: FilledButton(
              onPressed: _isSaving ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Text(_isEdit ? 'Lưu thay đổi' : 'Tạo danh mục'),
            ),
          ),
        ],
      ),
    );
  }
}
