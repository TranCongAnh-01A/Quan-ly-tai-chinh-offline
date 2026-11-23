import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/categories.dart' show categoryColorOptions;
import '../../../core/constants/wallets.dart';
import '../../../core/utils/currency_input_formatter.dart';
import '../../../logic/wallet/wallet_cubit.dart';

/// Mở sheet tạo (hoặc sửa nếu có [edit]) ví. Trả về mã ví, null nếu đóng.
Future<String?> showWalletEditor(BuildContext context, {WalletInfo? edit}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => BlocProvider.value(
      value: context.read<WalletCubit>(),
      child: WalletEditorSheet(edit: edit),
    ),
  );
}

class WalletEditorSheet extends StatefulWidget {
  final WalletInfo? edit;

  const WalletEditorSheet({super.key, this.edit});

  @override
  State<WalletEditorSheet> createState() => _WalletEditorSheetState();
}

class _WalletEditorSheetState extends State<WalletEditorSheet> {
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController();
  late String _iconKey;
  late Color _color;
  bool _isNegative = false;
  String? _nameError;
  bool _isSaving = false;

  bool get _isEdit => widget.edit != null;

  @override
  void initState() {
    super.initState();
    final edit = widget.edit;
    if (edit != null) {
      _nameController.text = edit.name;
      _balanceController.text = formatVndInput(edit.initialBalance);
      _isNegative = edit.initialBalance < 0;
      _iconKey = edit.iconKey;
      _color = edit.color;
    } else {
      _iconKey = 'ewallet';
      _color = categoryColorOptions[8];
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cubit = context.read<WalletCubit>();
    final name = _nameController.text.trim();

    String? error;
    if (name.isEmpty) {
      error = 'Nhập tên ví';
    } else if (cubit.isNameTaken(name, exceptKey: widget.edit?.key)) {
      error = 'Đã có ví tên này';
    }
    if (error != null) {
      setState(() => _nameError = error);
      return;
    }

    final raw = parseVndInput(_balanceController.text) ?? 0;
    final initial = _isNegative ? -raw : raw;

    setState(() => _isSaving = true);
    try {
      final String key;
      if (_isEdit) {
        key = widget.edit!.key;
        await cubit.edit(
          key,
          name: name,
          iconKey: _iconKey,
          colorValue: _color.toARGB32(),
          initialBalance: initial,
        );
      } else {
        key = await cubit.add(
          name: name,
          iconKey: _iconKey,
          colorValue: _color.toARGB32(),
          initialBalance: initial,
        );
      }
      if (mounted) Navigator.pop(context, key);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được ví: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle =
        theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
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
                  Text(
                    _isEdit ? 'Sửa ví' : 'Ví mới',
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),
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
                        child: Icon(walletIconForKey(_iconKey),
                            color: _color, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _nameController,
                          autofocus: !_isEdit,
                          maxLength: 30,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            labelText: 'Tên ví (VD: Momo, Techcombank)',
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
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _balanceController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [CurrencyInputFormatter()],
                    decoration: InputDecoration(
                      labelText: 'Số dư ban đầu',
                      helperText:
                          'Số tiền đang có trong ví lúc bắt đầu ghi chép',
                      suffixText: 'đ',
                      prefixText: _isNegative ? '−' : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Số dư đang âm'),
                    subtitle: const Text('VD thẻ tín dụng đang nợ'),
                    value: _isNegative,
                    onChanged: (v) => setState(() => _isNegative = v),
                  ),
                  const SizedBox(height: 8),
                  Text('Màu', style: labelStyle),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: categoryColorOptions.map((color) {
                      final selected = color.toARGB32() == _color.toARGB32();
                      return InkWell(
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
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Text('Biểu tượng', style: labelStyle),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: walletIconOptions.entries.map((entry) {
                      final selected = entry.key == _iconKey;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _iconKey = entry.key),
                        child: Container(
                          width: 44,
                          height: 44,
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
              child: Text(_isEdit ? 'Lưu thay đổi' : 'Tạo ví'),
            ),
          ),
        ],
      ),
    );
  }
}
