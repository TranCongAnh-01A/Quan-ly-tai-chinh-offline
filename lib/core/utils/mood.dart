import '../../data/models/expense.dart';
import '../../data/models/journal.dart';
import 'date_formatter.dart';

class Mood {
  final int value;
  final String emoji;
  final String label;

  const Mood(this.value, this.emoji, this.label);
}

const List<Mood> moods = [
  Mood(1, '😞', 'Rất tệ'),
  Mood(2, '🙁', 'Không vui'),
  Mood(3, '😐', 'Bình thường'),
  Mood(4, '🙂', 'Vui'),
  Mood(5, '😄', 'Rất vui'),
];

Mood? moodOf(int? value) {
  for (final m in moods) {
    if (m.value == value) return m;
  }
  return null;
}

/// Tổng CHI theo ngày (không tính thu nhập, chuyển tiền, vay nợ).
Map<DateTime, double> dailySpending(Iterable<Expense> expenses) {
  final map = <DateTime, double>{};
  for (final e in expenses) {
    if (e.isIncome || !e.countsAsIncomeOrExpense) continue;
    final day = dateOnly(e.date);
    map[day] = (map[day] ?? 0) + e.amount;
  }
  return map;
}

/// Đối chiếu tâm trạng với chi tiêu: "ngày buồn bạn chi nhiều hơn X%".
class MoodInsight {
  /// Số ngày và chi trung bình mỗi ngày của nhóm tâm trạng thấp (1–2).
  final int lowDays;
  final double lowAvg;

  /// Như trên cho nhóm tâm trạng tốt (4–5).
  final int highDays;
  final double highAvg;

  const MoodInsight({
    required this.lowDays,
    required this.lowAvg,
    required this.highDays,
    required this.highAvg,
  });

  /// Cần ít nhất ngần này ngày mỗi nhóm thì so sánh mới có nghĩa.
  static const int minDaysPerGroup = 3;

  /// Ngày buồn chi nhiều hơn ngày vui bao nhiêu % (âm = ít hơn).
  double get lowVsHighPercent =>
      highAvg <= 0 ? 0 : (lowAvg - highAvg) / highAvg * 100;

  /// Câu nhận xét, null nếu chưa đủ dữ liệu hoặc chênh lệch không đáng kể.
  String? get message {
    if (lowDays < minDaysPerGroup || highDays < minDaysPerGroup) return null;
    final p = lowVsHighPercent.round();
    if (p.abs() < 15) {
      return 'Tâm trạng gần như không ảnh hưởng tới chi tiêu của bạn.';
    }
    return p > 0
        ? 'Những ngày tâm trạng không tốt, bạn chi nhiều hơn khoảng $p% so với ngày vui.'
        : 'Những ngày vui, bạn chi nhiều hơn khoảng ${-p}% so với ngày tâm trạng không tốt.';
  }

  /// Tâm trạng của 1 ngày = trung bình các ghi chú có chọn cảm xúc ngày đó.
  /// Ngày không chi gì vẫn tính (chi 0) — bỏ đi sẽ thổi phồng mức chi.
  static MoodInsight compute(
    Iterable<Journal> journals,
    Iterable<Expense> expenses,
  ) {
    final moodByDay = <DateTime, List<int>>{};
    for (final j in journals) {
      final m = j.mood;
      if (m == null) continue;
      moodByDay.putIfAbsent(dateOnly(j.date), () => []).add(m);
    }
    final spend = dailySpending(expenses);

    var lowDays = 0, highDays = 0;
    double lowSum = 0, highSum = 0;
    moodByDay.forEach((day, values) {
      final avg = values.reduce((a, b) => a + b) / values.length;
      final amount = spend[day] ?? 0;
      if (avg <= 2) {
        lowDays++;
        lowSum += amount;
      } else if (avg >= 4) {
        highDays++;
        highSum += amount;
      }
    });

    return MoodInsight(
      lowDays: lowDays,
      lowAvg: lowDays == 0 ? 0 : lowSum / lowDays,
      highDays: highDays,
      highAvg: highDays == 0 ? 0 : highSum / highDays,
    );
  }
}
