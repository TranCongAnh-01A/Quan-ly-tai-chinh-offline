import 'package:isar_community/isar.dart';

part 'savings_goal.g.dart';

/// Mục tiêu tiết kiệm (VD "Mua laptop 20 triệu").
///
/// Là "phong bì ảo": góp vào mục tiêu chỉ ghi lại tiến độ, KHÔNG trừ tiền ví
/// — tiền vẫn nằm trong ví của bạn, chỉ là đã được "để dành" cho mục tiêu.
/// Nhờ vậy tổng tài sản và thống kê thu chi không bị ảnh hưởng.
@collection
class SavingsGoal {
  Id id = Isar.autoIncrement;

  late String name;

  late double targetAmount;

  /// Khóa icon trong categoryIconOptions.
  late String iconKey;

  late int colorValue;

  /// Hạn hoàn thành (tùy chọn) — để gợi ý mỗi tháng cần góp bao nhiêu.
  DateTime? deadline;

  late DateTime createdAt;

  /// Đã đóng (hoàn thành hoặc bỏ): xếp xuống cuối danh sách.
  bool isClosed = false;

  /// Các lần góp (số dương) / rút (số âm).
  List<GoalEntry> entries = [];
}

@embedded
class GoalEntry {
  /// Dương = góp thêm, âm = rút bớt.
  double amount = 0;

  DateTime? date;

  String? note;
}

extension SavingsGoalProgress on SavingsGoal {
  double get savedAmount =>
      entries.fold<double>(0, (sum, e) => sum + e.amount);

  double get remainingAmount {
    final r = targetAmount - savedAmount;
    return r < 0 ? 0 : r;
  }

  /// 0.0 → 1.0 (giới hạn ở 1.0 khi góp vượt).
  double get progress {
    if (targetAmount <= 0) return 0;
    return (savedAmount / targetAmount).clamp(0.0, 1.0);
  }

  bool get isReached => savedAmount >= targetAmount;

  /// Cần góp trung bình mỗi tháng để kịp hạn. Null nếu không có hạn, đã đủ,
  /// hoặc đã quá hạn.
  double? monthlyNeeded(DateTime now) {
    final d = deadline;
    if (d == null || isReached) return null;
    final months = (d.year - now.year) * 12 + (d.month - now.month);
    if (months < 0) return null;
    // Tính cả tháng hiện tại
    return remainingAmount / (months + 1);
  }
}
