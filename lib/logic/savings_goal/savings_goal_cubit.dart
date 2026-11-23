import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/savings_goal.dart';
import '../../data/repositories/savings_goal_repository.dart';

class SavingsGoalState extends Equatable {
  final List<SavingsGoal> goals;
  final bool loaded;
  final int revision;

  const SavingsGoalState({
    this.goals = const [],
    this.loaded = false,
    this.revision = 0,
  });

  List<SavingsGoal> get active => goals.where((g) => !g.isClosed).toList();

  /// Tổng đã để dành cho các mục tiêu đang theo đuổi.
  double get totalSaved =>
      active.fold(0.0, (sum, g) => sum + g.savedAmount);

  double get totalTarget =>
      active.fold(0.0, (sum, g) => sum + g.targetAmount);

  SavingsGoal? byId(int id) {
    for (final g in goals) {
      if (g.id == id) return g;
    }
    return null;
  }

  @override
  List<Object?> get props => [revision, loaded];
}

class SavingsGoalCubit extends Cubit<SavingsGoalState> {
  final SavingsGoalRepository _repo;
  StreamSubscription? _sub;

  SavingsGoalCubit({SavingsGoalRepository? repository})
      : _repo = repository ?? SavingsGoalRepository(),
        super(const SavingsGoalState()) {
    _sub = _repo.watchChanges().listen((_) => load());
  }

  Future<void> load() async {
    final goals = await _repo.getAll();
    if (isClosed) return;
    emit(SavingsGoalState(
      goals: goals,
      loaded: true,
      revision: state.revision + 1,
    ));
  }

  Future<int> save(SavingsGoal goal) async {
    final id = await _repo.save(goal);
    await load();
    return id;
  }

  Future<void> contribute(int goalId, double amount, {String? note}) async {
    await _repo.addEntry(goalId, amount, note: note);
    await load();
  }

  Future<void> removeEntry(int goalId, int index) async {
    await _repo.removeEntry(goalId, index);
    await load();
  }

  Future<void> setClosed(SavingsGoal goal, bool closed) async {
    goal.isClosed = closed;
    await save(goal);
  }

  Future<void> delete(int goalId) async {
    await _repo.delete(goalId);
    await load();
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
