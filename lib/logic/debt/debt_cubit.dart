import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/debt.dart';
import '../../data/repositories/debt_repository.dart';
import '../../data/repositories/expense_repository.dart';

class DebtState extends Equatable {
  final List<DebtSummary> debts;
  final bool loaded;
  final int revision;

  const DebtState({
    this.debts = const [],
    this.loaded = false,
    this.revision = 0,
  });

  /// Cho vay (người ta nợ mình) / đi vay (mình nợ), khoản chưa xong trước,
  /// rồi mới tới khoản đã trả xong; trong mỗi nhóm khoản mới nhất trước.
  List<DebtSummary> ofKind({required bool lending}) {
    final list = debts.where((d) => d.debt.isLending == lending).toList();
    list.sort((a, b) {
      if (a.isSettled != b.isSettled) return a.isSettled ? 1 : -1;
      return b.debt.date.compareTo(a.debt.date);
    });
    return list;
  }

  /// Tổng còn phải thu (người khác nợ mình).
  double get totalOwedToMe => _remaining(lending: true);

  /// Tổng mình còn nợ.
  double get totalIOwe => _remaining(lending: false);

  double _remaining({required bool lending}) => debts
      .where((d) => d.debt.isLending == lending)
      .fold(0.0, (sum, d) => sum + d.remaining);

  DebtSummary? byId(int id) {
    for (final d in debts) {
      if (d.debt.id == id) return d;
    }
    return null;
  }

  @override
  List<Object?> get props => [revision, loaded];
}

class DebtCubit extends Cubit<DebtState> {
  final DebtRepository _repo;
  final List<StreamSubscription> _subs = [];

  DebtCubit({DebtRepository? repository, ExpenseRepository? expenseRepository})
      : _repo = repository ?? DebtRepository(),
        super(const DebtState()) {
    _subs.add(_repo.watchChanges().listen((_) => load()));
    // Trả nợ là ghi Expense, và xóa giao dịch ở màn Chi tiêu cũng đổi tiến độ
    _subs.add((expenseRepository ?? ExpenseRepository())
        .watchChanges()
        .listen((_) => load()));
  }

  Future<void> load() async {
    final debts = await _repo.getAll();
    if (isClosed) return;
    emit(DebtState(debts: debts, loaded: true, revision: state.revision + 1));
  }

  Future<int> add({
    required String personName,
    required bool isLending,
    required double amount,
    required DateTime date,
    DateTime? dueDate,
    String? note,
    String? walletKey,
  }) async {
    final id = await _repo.add(
      personName: personName,
      isLending: isLending,
      amount: amount,
      date: date,
      dueDate: dueDate,
      note: note,
      walletKey: walletKey,
    );
    await load();
    return id;
  }

  Future<void> update(Debt debt) async {
    await _repo.update(debt);
    await load();
  }

  Future<void> addRepayment(
    int debtId, {
    required double amount,
    required String walletKey,
    required DateTime date,
    String? note,
  }) async {
    await _repo.addRepayment(
      debtId,
      amount: amount,
      walletKey: walletKey,
      date: date,
      note: note,
    );
    await load();
  }

  Future<void> delete(int debtId, {required bool deleteEntries}) async {
    await _repo.delete(debtId, deleteEntries: deleteEntries);
    await load();
  }

  @override
  Future<void> close() {
    for (final s in _subs) {
      s.cancel();
    }
    return super.close();
  }
}
