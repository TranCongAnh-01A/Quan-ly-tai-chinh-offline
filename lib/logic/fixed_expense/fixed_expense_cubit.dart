import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/utils/recurrence.dart';
import '../../data/models/fixed_expense.dart';
import '../../data/repositories/fixed_expense_repository.dart';
import '../../services/reminder_service.dart';
import 'fixed_expense_state.dart';

/// Cubit quản lý danh sách template chi tiêu cố định.
///
/// Trách nhiệm:
///   - CRUD template (thêm/sửa/xóa mẫu chi tiêu)
///   - Thực thi thanh toán nhanh (execute → tạo Expense thật)
///   - Auto-refresh qua Isar watcher
class FixedExpenseCubit extends Cubit<FixedExpenseState> {
  final FixedExpenseRepository _repository;

  /// Hẹn lại thông báo nhắc sau mỗi lần danh sách thay đổi. Test truyền hàm
  /// giả để không đụng plugin.
  final Future<void> Function(List<FixedExpense>) _reschedule;
  StreamSubscription? _watchSubscription;

  FixedExpenseCubit({
    FixedExpenseRepository? repository,
    Future<void> Function(List<FixedExpense>)? rescheduleReminders,
  })  : _repository = repository ?? FixedExpenseRepository(),
        _reschedule =
            rescheduleReminders ?? ReminderService.instance.rescheduleAll,
        super(const FixedExpenseLoading()) {
    _watchSubscription = _repository.watchChanges().listen((_) {
      loadTemplates();
    });
  }

  /// Tải tất cả template.
  Future<void> loadTemplates() async {
    try {
      final templates = await _repository.getAll();
      emit(FixedExpenseLoaded(templates: templates));
      unawaited(_reschedule(templates));
    } catch (e) {
      emit(FixedExpenseError('Lỗi tải template: $e'));
    }
  }

  /// Thêm template mới.
  Future<void> addTemplate({
    required String title,
    required double amount,
    required String categoryId,
    String? note,
    int? dueDay,
    bool remind = true,
    String? walletKey,
  }) async {
    final template = FixedExpense()
      ..title = title
      ..amount = amount
      ..categoryId = categoryId
      ..note = note
      ..createdAt = DateTime.now()
      ..dueDay = dueDay
      ..remind = remind
      ..walletKey = walletKey
      ..lastHandledPeriod = dueDay == null
          ? null
          : Recurrence.initialHandledPeriod(dueDay, DateTime.now());

    await _repository.add(template);
    // Isar watcher sẽ trigger loadTemplates() tự động
  }

  /// Cập nhật template.
  Future<void> updateTemplate(FixedExpense template) async {
    await _repository.update(template);
  }

  /// Xóa template.
  Future<void> deleteTemplate(int id) async {
    await _repository.delete(id);
  }

  /// Xác nhận đã trả — lúc này mới tạo giao dịch và trừ tiền ví.
  ///
  /// [period] là kỳ đang trả với khoản lặp hằng tháng (null với khoản trả tay).
  Future<void> confirmFixedExpense(
    FixedExpense template, {
    required String walletKey,
    int? period,
    double? amount,
  }) async {
    await _repository.executeFixedExpense(
      template,
      walletKey: walletKey,
      period: period,
      amount: amount,
    );
  }

  /// Bỏ qua 1 kỳ (không phải trả kỳ này) — không trừ tiền.
  Future<void> skipPeriod(FixedExpense template, int period) async {
    await _repository.skipPeriod(template, period);
  }

  @override
  Future<void> close() {
    _watchSubscription?.cancel();
    return super.close();
  }
}
