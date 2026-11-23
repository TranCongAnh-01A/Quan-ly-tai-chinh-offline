import 'package:isar_community/isar.dart';

import '../../services/database_service.dart';
import '../models/savings_goal.dart';

class SavingsGoalRepository {
  Isar get _db => DatabaseService.instance;

  /// Mục tiêu đang theo đuổi trước, đã đóng sau; trong nhóm theo ngày tạo.
  Future<List<SavingsGoal>> getAll() async {
    final goals = await _db.savingsGoals.where().findAll();
    goals.sort((a, b) {
      if (a.isClosed != b.isClosed) return a.isClosed ? 1 : -1;
      return a.createdAt.compareTo(b.createdAt);
    });
    return goals;
  }

  Future<int> save(SavingsGoal goal) =>
      _db.writeTxn(() => _db.savingsGoals.put(goal));

  /// Góp (amount > 0) hoặc rút (amount < 0).
  Future<void> addEntry(int goalId, double amount, {String? note}) async {
    await _db.writeTxn(() async {
      final goal = await _db.savingsGoals.get(goalId);
      if (goal == null) throw StateError('Mục tiêu không còn tồn tại');
      goal.entries = [
        ...goal.entries,
        GoalEntry()
          ..amount = amount
          ..date = DateTime.now()
          ..note = note,
      ];
      await _db.savingsGoals.put(goal);
    });
  }

  /// Xóa 1 lần góp/rút theo vị trí trong danh sách.
  Future<void> removeEntry(int goalId, int index) async {
    await _db.writeTxn(() async {
      final goal = await _db.savingsGoals.get(goalId);
      if (goal == null || index < 0 || index >= goal.entries.length) return;
      goal.entries = [...goal.entries]..removeAt(index);
      await _db.savingsGoals.put(goal);
    });
  }

  Future<void> delete(int goalId) =>
      _db.writeTxn(() => _db.savingsGoals.delete(goalId));

  Stream<void> watchChanges() => _db.savingsGoals.watchLazy();
}
