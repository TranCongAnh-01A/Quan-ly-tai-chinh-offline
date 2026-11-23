import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/wallets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/currency_input_formatter.dart';
import '../../../data/models/debt.dart';
import '../../../data/repositories/debt_repository.dart';
import '../../../logic/debt/debt_cubit.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/wallet_picker.dart';

/// Tạo khoản vay mới, hoặc sửa [edit].
Future<void> showDebtEditor(
  BuildContext context, {
  bool isLending = true,
  Debt? edit,
}) {
  return showAppSheet<void>(
    context,
    (_) => BlocProvider.value(
      value: context.read<DebtCubit>(),
      child: _DebtEditor(isLending: edit?.isLending ?? isLending, edit: edit),
    ),
  );
}

class _DebtEditor extends StatefulWidget {
  final bool isLending;
  final Debt? edit;

  const _DebtEditor({required this.isLending, this.edit});

  @override
  State<_DebtEditor> createState() => _DebtEditorState();
}

class _DebtEditorState extends State<_DebtEditor> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late bool _isLending = widget.isLending;
  DateTime _date = DateTime.now();
  DateTime? _dueDate;
  bool _recordInWallet = true;
  String _walletKey = defaultWalletKey();
  String? _nameError;
  String? _amountError;
  bool _busy = false;

  bool get _isEdit => widget.edit != null;

  @override
  void initState() {
    super.initState();
    final d = widget.edit;
    if (d != null) {
      _name.text = d.personName;
      _amount.text = formatVndInput(d.amount);
      _note.text = d.note ?? '';
      _date = d.date;
      _dueDate = d.dueDate;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final amount = parseVndInput(_amount.text);
    setState(() {
      _nameError = name.isEmpty ? 'Nhập tên người' : null;
      _amountError = (amount == null || amount <= 0) ? 'Nhập số tiền' : null;
    });
    if (_nameError != null || _amountError != null) return;

    setState(() => _busy = true);
    final cubit = context.read<DebtCubit>();
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    if (_isEdit) {
      final d = widget.edit!
        ..personName = name
        ..amount = amount!
        ..date = _date
        ..dueDate = _dueDate
        ..note = note;
      await cubit.update(d);
    } else {
      await cubit.add(
        personName: name,
        isLending: _isLending,
        amount: amount!,
        date: _date,
        dueDate: _dueDate,
        note: note,
        walletKey: _recordInWallet ? _walletKey : null,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FormSheetScaffold(
      title: _isEdit ? 'Sửa khoản vay' : 'Khoản vay mới',
      submitLabel: _isEdit ? 'Lưu thay đổi' : 'Tạo khoản',
      onSubmit: _busy ? null : _save,
      children: [
        if (!_isEdit) ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: true,
                label: Text('Tôi cho vay'),
                icon: Icon(Icons.call_made),
              ),
              ButtonSegment(
                value: false,
                label: Text('Tôi đi vay'),
                icon: Icon(Icons.call_received),
              ),
            ],
            selected: {_isLending},
            onSelectionChanged: (v) => setState(() => _isLending = v.first),
          ),
          const SizedBox(height: 16),
        ],
        TextField(
          controller: _name,
          autofocus: !_isEdit,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: _isLending ? 'Người vay' : 'Người cho tôi vay',
            errorText: _nameError,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        AmountField(
          controller: _amount,
          label: 'Số tiền gốc',
          errorText: _amountError,
          helperText: _isEdit
              ? 'Đổi số gốc không sửa các dòng tiền đã ghi trong ví'
              : null,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DateField(
                label: 'Ngày vay',
                value: _date,
                onChanged: (d) => setState(() => _date = d),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DateField(
                label: 'Hạn trả',
                value: _dueDate,
                onChanged: (d) => setState(() => _dueDate = d),
                onClear: () => setState(() => _dueDate = null),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          decoration: InputDecoration(
            labelText: 'Ghi chú',
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        if (!_isEdit) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_isLending
                ? 'Trừ tiền khỏi ví'
                : 'Cộng tiền vào ví'),
            subtitle: const Text(
              'Tắt nếu khoản vay có từ trước khi dùng app',
            ),
            value: _recordInWallet,
            onChanged: (v) => setState(() => _recordInWallet = v),
          ),
          if (_recordInWallet)
            WalletPicker(
              selectedKey: _walletKey,
              onSelected: (k) => setState(() => _walletKey = k),
            ),
          const SizedBox(height: 4),
          Text(
            'Vay/cho vay không tính là thu nhập hay chi tiêu.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

/// Ghi nhận 1 lần trả nợ (một phần hoặc hết).
Future<void> showRepaymentSheet(BuildContext context, DebtSummary summary) {
  return showAppSheet<void>(
    context,
    (_) => BlocProvider.value(
      value: context.read<DebtCubit>(),
      child: _RepaymentSheet(summary: summary),
    ),
  );
}

class _RepaymentSheet extends StatefulWidget {
  final DebtSummary summary;

  const _RepaymentSheet({required this.summary});

  @override
  State<_RepaymentSheet> createState() => _RepaymentSheetState();
}

class _RepaymentSheetState extends State<_RepaymentSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _walletKey = defaultWalletKey();
  DateTime _date = DateTime.now();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _amount.text = formatVndInput(widget.summary.remaining);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseVndInput(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Nhập số tiền');
      return;
    }
    if (amount > widget.summary.remaining + 0.5) {
      setState(() => _error =
          'Lớn hơn số còn lại (${formatVND(widget.summary.remaining)})');
      return;
    }
    setState(() => _busy = true);
    await context.read<DebtCubit>().addRepayment(
          widget.summary.debt.id,
          amount: amount,
          walletKey: _walletKey,
          date: _date,
          note: _note.text,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.summary.debt;
    return FormSheetScaffold(
      title: d.isLending ? '${d.personName} trả tiền' : 'Trả nợ ${d.personName}',
      submitLabel: 'Ghi nhận',
      onSubmit: _busy ? null : _save,
      children: [
        AmountField(
          controller: _amount,
          autofocus: true,
          errorText: _error,
          helperText: 'Còn lại ${formatVND(widget.summary.remaining)}',
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 12),
        Text(d.isLending ? 'Nhận vào ví' : 'Trả từ ví'),
        const SizedBox(height: 8),
        WalletPicker(
          selectedKey: _walletKey,
          onSelected: (k) => setState(() => _walletKey = k),
        ),
        const SizedBox(height: 12),
        DateField(
          label: 'Ngày',
          value: _date,
          onChanged: (v) => setState(() => _date = v),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          decoration: InputDecoration(
            labelText: 'Ghi chú',
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }
}
