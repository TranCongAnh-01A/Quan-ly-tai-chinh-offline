import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/constants/categories.dart';
import '../../../core/constants/wallets.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_input_formatter.dart';
import '../../../core/utils/quick_entry_parser.dart';
import '../../../services/receipt_ocr_service.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/receipt_storage.dart';
import '../../../data/models/expense.dart';
import '../../../logic/budget/budget_cubit.dart';
import '../../../logic/budget/budget_state.dart';
import '../../../logic/expense/expense_cubit.dart';
import '../../widgets/category_picker.dart';
import '../../widgets/wallet_picker.dart';
import '../auth/auth_wrapper.dart';

enum TransactionType { expense, income, transfer }

class AddExpenseScreen extends StatefulWidget {
  final Expense? editExpense;

  /// Điền sẵn từ ô nhập nhanh (khi người dùng bấm "Sửa chi tiết").
  final QuickEntry? prefill;

  const AddExpenseScreen({super.key, this.editExpense, this.prefill});

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  String _selectedCategory = 'food';
  TransactionType _txType = TransactionType.expense;
  late DateTime _selectedDate;
  bool _isSaving = false;
  bool _amountError = false;

  /// Ví chi/nhận tiền. Với chuyển tiền: ví nguồn.
  String _walletKey = defaultWalletKey();

  /// Chuyển tiền: ví đích.
  String? _toWalletKey;

  /// Tên file ảnh hóa đơn (xem ReceiptStorage — KHÔNG lưu đường dẫn tuyệt đối)
  String? _receiptImagePath;

  /// Ảnh được chụp/chọn trong phiên làm việc này. Nếu người dùng thoát mà
  /// không lưu, hoặc thay bằng ảnh khác, các file này phải được xóa để không
  /// tích tụ ảnh mồ côi trong thư mục documents.
  final List<String> _sessionFiles = [];
  bool _savedSuccessfully = false;

  bool get _isEditMode => widget.editExpense != null;

  /// Giữ trường `source` đời cũ khớp với ví: bản app cũ đọc backup mới vẫn
  /// xếp được giao dịch vào Tiền mặt / Tài khoản.
  FundingSource get _legacySource =>
      _walletKey == cashWalletKey ? FundingSource.cash : FundingSource.bank;

  /// Giữ [current] nếu nó là danh mục đang chọn được của loại thu/chi này,
  /// không thì lấy danh mục đầu tiên của loại đó.
  static String _categoryForType(String current, {required bool isIncome}) {
    final options = selectableCategories(isIncome: isIncome);
    if (options.any((c) => c.id == current)) return current;
    if (options.isNotEmpty) return options.first.id;
    return isIncome ? defaultIncomeCategoryId : fallbackExpenseCategoryId;
  }

  @override
  void initState() {
    super.initState();
    if (!_isEditMode) {
      _selectedCategory = _categoryForType(_selectedCategory, isIncome: false);
    }
    if (_isEditMode) {
      final e = widget.editExpense!;
      _amountController.text = CurrencyInputFormatter()
          .formatEditUpdate(
            TextEditingValue.empty,
            TextEditingValue(text: e.amount.round().toString()),
          )
          .text;
      _noteController.text = e.note ?? '';
      _selectedCategory = e.category;
      
      if (e.isTransfer) {
        _txType = TransactionType.transfer;
      } else {
        _txType = e.isIncome ? TransactionType.income : TransactionType.expense;
      }
      
      _selectedDate = e.date;
      _walletKey = e.effectiveWalletKey;
      _toWalletKey = e.effectiveToWalletKey;
      _receiptImagePath = e.receiptImagePath;
    } else {
      _selectedDate = DateTime.now();
      final q = widget.prefill;
      if (q != null) {
        if (q.amount != null) {
          _amountController.text = formatVndInput(q.amount!);
        }
        _noteController.text = q.note;
        _txType = q.isIncome ? TransactionType.income : TransactionType.expense;
        _selectedCategory = _categoryForType(
          q.categoryId ?? '',
          isIncome: q.isIncome,
        );
        // Giữ giờ hiện tại, chỉ đổi ngày
        final now = DateTime.now();
        _selectedDate = DateTime(q.date.year, q.date.month, q.date.day,
            now.hour, now.minute);
        if (q.walletKey != null) _walletKey = q.walletKey!;
      }
    }

    _amountController.addListener(() {
      if (_amountError && _amountController.text.isNotEmpty) {
        setState(() => _amountError = false);
      }
    });
  }

  @override
  void dispose() {
    // Dọn ảnh đã chụp trong phiên này nhưng cuối cùng không được lưu
    for (final fileName in _sessionFiles) {
      if (_savedSuccessfully && fileName == _receiptImagePath) continue;
      ReceiptStorage.delete(fileName);
    }

    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickReceipt(ImageSource source) async {
    final picker = ImagePicker();
    AuthWrapper.pauseLock = true;
    try {
      final pickedFile = await picker.pickImage(
        source: source,
        imageQuality: 75, // Tối ưu dung lượng
        // 1600px: chữ nhỏ trên hóa đơn vẫn đủ nét để OCR đọc được
        maxWidth: 1600,
      );

      if (pickedFile != null) {
        final fileName = await ReceiptStorage.save(pickedFile.path);
        final replaced = _receiptImagePath;

        _sessionFiles.add(fileName);
        if (mounted) {
          setState(() => _receiptImagePath = fileName);
        }

        // Đọc tổng tiền/ngày trên hóa đơn (offline, ML Kit trên máy)
        await _applyReceiptScan(pickedFile.path);

        // Ảnh vừa chụp ở phiên này mà đã bị thay thế → xóa ngay, nó chưa
        // từng được giao dịch nào tham chiếu.
        if (replaced != null && _sessionFiles.remove(replaced)) {
          await ReceiptStorage.delete(replaced);
        }
      }
    } finally {
      AuthWrapper.pauseLock = false;
    }
  }

  /// Điền số tiền / ngày / ghi chú từ ảnh hóa đơn. Chỉ điền ô đang trống
  /// (ngày thì chỉ khi chưa đổi), không ghi đè thứ người dùng đã nhập.
  Future<void> _applyReceiptScan(String path) async {
    if (!ReceiptOcrService.supported) return;
    final scan = await ReceiptOcrService.scan(path);
    if (!mounted || scan == null || scan.isEmpty) return;
    final filled = <String>[];
    setState(() {
      if (scan.total != null && _amountController.text.trim().isEmpty) {
        _amountController.text = formatVndInput(scan.total!);
        filled.add(formatVndInput(scan.total!));
      }
      if (scan.date != null && !_isEditMode) {
        _selectedDate = DateTime(scan.date!.year, scan.date!.month,
            scan.date!.day, _selectedDate.hour, _selectedDate.minute);
        filled.add('ngày ${scan.date!.day}/${scan.date!.month}');
      }
      if (scan.merchant != null && _noteController.text.trim().isEmpty) {
        _noteController.text = scan.merchant!;
        filled.add(scan.merchant!);
      }
    });
    if (filled.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Đã đọc hóa đơn: ${filled.join(' · ')}'
          '${scan.totalFromKeyword ? '' : ' — kiểm tra lại số tiền'}'),
    ));
  }

  /// Bỏ ảnh khỏi giao dịch.
  ///
  /// Chỉ xóa file ngay nếu đó là ảnh vừa chụp ở phiên này. Ảnh của giao dịch
  /// đã lưu chỉ được xóa sau khi lưu thành công — tránh mất ảnh nếu người
  /// dùng đổi ý và thoát màn hình.
  void _removeReceipt() {
    final removed = _receiptImagePath;
    setState(() => _receiptImagePath = null);

    if (removed != null && _sessionFiles.remove(removed)) {
      ReceiptStorage.delete(removed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Sửa giao dịch' : 'Thêm giao dịch'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _isSaving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.actionGreen,
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Lưu'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Toggle Loại giao dịch ──
            Center(
              child: SegmentedButton<TransactionType>(
                segments: [
                  ButtonSegment(
                    value: TransactionType.expense,
                    label: const Text('Chi tiêu'),
                    icon: Icon(PhosphorIcons.arrowUpRight(PhosphorIconsStyle.bold)),
                  ),
                  ButtonSegment(
                    value: TransactionType.income,
                    label: const Text('Thu nhập'),
                    icon: Icon(PhosphorIcons.arrowDownLeft(PhosphorIconsStyle.bold)),
                  ),
                  ButtonSegment(
                    value: TransactionType.transfer,
                    label: const Text('Chuyển tiền'),
                    icon: Icon(PhosphorIcons.arrowsLeftRight(PhosphorIconsStyle.bold)),
                  ),
                ],
                selected: {_txType},
                onSelectionChanged: (value) {
                  setState(() {
                    _txType = value.first;
                    if (_txType == TransactionType.transfer) {
                      _selectedCategory = 'transfer';
                      // Chọn sẵn ví đích: ví đang dùng đầu tiên khác ví nguồn
                      _toWalletKey ??= WalletRegistry.active
                          .map((w) => w.key)
                          .where((k) => k != _walletKey)
                          .firstOrNull;
                    } else {
                      _selectedCategory = _categoryForType(
                        _selectedCategory,
                        isIncome: _txType == TransactionType.income,
                      );
                    }
                  });
                },
                style: ButtonStyle(
                  backgroundColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.selected)) {
                      if (_txType == TransactionType.income) return AppTheme.actionGreen.withValues(alpha: 0.15);
                      if (_txType == TransactionType.expense) return AppTheme.expenseRed.withValues(alpha: 0.15);
                      return theme.colorScheme.primary.withValues(alpha: 0.15);
                    }
                    return null;
                  }),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // ── Nguồn tiền ──
            if (_txType == TransactionType.transfer) ...[
              Text('Từ ví', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              WalletPicker(
                selectedKey: _walletKey,
                onSelected: (key) => setState(() {
                  _walletKey = key;
                  if (_toWalletKey == key) _toWalletKey = null;
                }),
              ),
              Center(
                child: IconButton.filledTonal(
                  tooltip: 'Đảo chiều',
                  onPressed: _toWalletKey == null
                      ? null
                      : () => setState(() {
                            final from = _walletKey;
                            _walletKey = _toWalletKey!;
                            _toWalletKey = from;
                          }),
                  icon: const Icon(Icons.swap_vert),
                ),
              ),
              Text('Đến ví', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              WalletPicker(
                selectedKey: _toWalletKey ?? '',
                excludeKey: _walletKey,
                onSelected: (key) => setState(() => _toWalletKey = key),
              ),
            ] else ...[
              Text(
                _txType == TransactionType.income ? 'Nhận vào ví' : 'Chi từ ví',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              WalletPicker(
                selectedKey: _walletKey,
                onSelected: (key) => setState(() => _walletKey = key),
              ),
            ],

            const SizedBox(height: 24),

            // ── Số tiền ──
            Text('Số tiền (VND)', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                CurrencyInputFormatter(),
              ],
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: _txType == TransactionType.income
                    ? AppTheme.actionGreen
                    : (_txType == TransactionType.expense ? AppTheme.expenseRed : theme.colorScheme.primary),
              ),
              decoration: InputDecoration(
                hintText: '0',
                suffixText: '₫',
                suffixStyle: theme.textTheme.headlineMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: _amountError ? AppTheme.expenseRed : theme.colorScheme.outline,
                    width: _amountError ? 2.0 : 1.0,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: _amountError ? AppTheme.expenseRed : theme.colorScheme.primary,
                    width: 2.0,
                  ),
                ),
              ),
              autofocus: true,
            ),

            const SizedBox(height: 24),

            if (_txType != TransactionType.transfer) ...[
              Text('Danh mục', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              CategoryPicker(
                selectedCategoryId: _selectedCategory,
                isIncome: _txType == TransactionType.income,
                onSelected: (id) => setState(() => _selectedCategory = id),
              ),
              const SizedBox(height: 24),
            ],

            // ── Ngày ──
            Text('Ngày', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.3)),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(PhosphorIcons.calendarBlank(), size: 20, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Text(formatDateFull(_selectedDate), style: theme.textTheme.bodyLarge),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ── Hóa đơn ──
            Text('Hóa đơn', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (_receiptImagePath != null)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(ReceiptStorage.resolve(_receiptImagePath)!),
                      height: 120,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        height: 120,
                        width: double.infinity,
                        alignment: Alignment.center,
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: Text(
                          'Không đọc được ảnh hóa đơn',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filled(
                      onPressed: _removeReceipt,
                      icon: Icon(PhosphorIcons.x()),
                      style: IconButton.styleFrom(backgroundColor: Colors.black54),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickReceipt(ImageSource.camera),
                      icon: Icon(PhosphorIcons.camera()),
                      label: const Text('Chụp ảnh'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickReceipt(ImageSource.gallery),
                      icon: Icon(PhosphorIcons.image()),
                      label: const Text('Thư viện'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 24),

            // ── Ghi chú ──
            Text('Ghi chú (tùy chọn)', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            TextField(
              controller: _noteController,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Ví dụ: Cà phê sáng với bạn...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('vi', 'VN'),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save() async {
    final amountText = _amountController.text.trim();
    final cleanAmountText = amountText.replaceAll(RegExp(r'[^\d]'), '');
    final amount = double.tryParse(cleanAmountText);

    if (amountText.isEmpty || amount == null || amount <= 0) {
      setState(() => _amountError = true);
      return;
    }

    if (_txType == TransactionType.transfer &&
        (_toWalletKey == null || _toWalletKey == _walletKey)) {
      _showError('Chọn ví nhận tiền khác ví chuyển');
      return;
    }

    final expenseCubit = context.read<ExpenseCubit>();
    final isIncome = _txType == TransactionType.income;
    final isTransfer = _txType == TransactionType.transfer;
    final finalCategory = isTransfer ? 'transfer' : _selectedCategory;

    // ── Kiểm tra cảnh báo hạn mức (chỉ áp dụng cho chi tiêu, không phải thu nhập/chuyển tiền) ──
    if (!isIncome && !isTransfer) {
      final budgetCubit = context.read<BudgetCubit>();
      final oldExpense = _isEditMode ? widget.editExpense! : null;
      // Chỉ khoản CHI (không phải thu nhập/chuyển tiền) mới nằm trong spending,
      // nên chỉ khoản chi cũ mới được trừ ra khi tính lại cảnh báo.
      final oldCounted =
          oldExpense != null && !oldExpense.isIncome && !oldExpense.isTransfer;
      final warning = await budgetCubit.checkBudgetWarning(
        finalCategory,
        amount,
        // Tra hạn mức theo tháng của giao dịch, không phải tháng đang xem
        date: _selectedDate,
        oldAmount: oldCounted ? oldExpense.amount : 0.0,
        oldCategoryId: oldCounted ? oldExpense.category : null,
        oldDate: oldCounted ? oldExpense.date : null,
      );

      if (warning != null && mounted) {
        final categoryName = getCategoryById(finalCategory).name;
        final shouldContinue = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: Icon(
              warning.status == BudgetStatus.exceeded
                  ? Icons.warning_amber_rounded
                  : Icons.info_outline_rounded,
              color: warning.status == BudgetStatus.exceeded
                  ? AppTheme.dangerRed
                  : Colors.orange,
              size: 40,
            ),
            title: Text(
              warning.status == BudgetStatus.exceeded
                  ? 'Vượt hạn mức!'
                  : 'Sắp vượt hạn mức',
            ),
            content: Text(
              'Danh mục "$categoryName" sẽ đạt ${warning.percentage}% hạn mức '
              'tháng ${_selectedDate.month}/${_selectedDate.year}.\n'
              'Bạn có chắc chắn muốn lưu giao dịch này?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: FilledButton.styleFrom(
                  backgroundColor: warning.status == BudgetStatus.exceeded
                      ? AppTheme.dangerRed
                      : Colors.orange,
                ),
                child: const Text('Vẫn lưu'),
              ),
            ],
          ),
        );

        if (shouldContinue != true) return;
      }
    }

    setState(() => _isSaving = true);

    try {
      if (_isEditMode) {
        final updated = Expense()
          ..id = widget.editExpense!.id
          ..amount = amount
          ..category = finalCategory
          ..isIncome = isIncome
          ..isTransfer = isTransfer
          ..source = _legacySource
          ..walletKey = _walletKey
          ..toWalletKey = isTransfer ? _toWalletKey : null
          ..isDebt = widget.editExpense!.isDebt
          ..debtId = widget.editExpense!.debtId
          ..receiptImagePath = _receiptImagePath
          ..date = _selectedDate
          ..note = _noteController.text.trim().isEmpty ? null : _noteController.text.trim()
          ..isFixed = widget.editExpense!.isFixed
          ..createdAt = widget.editExpense!.createdAt;
        await expenseCubit.updateExpense(updated);
      } else {
        await expenseCubit.addExpense(
          amount: amount,
          category: finalCategory,
          isIncome: isIncome,
          isTransfer: isTransfer,
          source: _legacySource,
          walletKey: _walletKey,
          toWalletKey: isTransfer ? _toWalletKey : null,
          receiptImagePath: _receiptImagePath,
          date: _selectedDate,
          note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
        );
      }

      _savedSuccessfully = true;

      // Ảnh cũ không còn giao dịch nào trỏ tới → xóa để không tích tụ file rác
      final oldReceipt = widget.editExpense?.receiptImagePath;
      if (oldReceipt != null &&
          ReceiptStorage.fileNameOf(oldReceipt) !=
              (_receiptImagePath == null
                  ? null
                  : ReceiptStorage.fileNameOf(_receiptImagePath!))) {
        await ReceiptStorage.delete(oldReceipt);
      }

      if (mounted) Navigator.pop(context);
    } catch (e) {
      _showError('Lỗi lưu dữ liệu: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.expenseRed,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
