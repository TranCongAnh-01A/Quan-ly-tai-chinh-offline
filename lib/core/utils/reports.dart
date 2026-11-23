import '../../data/models/expense.dart';
import 'recurrence.dart';

/// Thu/chi của 1 tháng.
class MonthTotals {
  final int period; // năm*100 + tháng
  final double income;
  final double expense;
  final Map<String, double> expenseByCategory;

  const MonthTotals({
    required this.period,
    required this.income,
    required this.expense,
    required this.expenseByCategory,
  });

  double get net => income - expense;
}

/// Thay đổi của 1 danh mục giữa 2 kỳ.
class CategoryChange {
  final String categoryId;
  final double previous;
  final double current;

  const CategoryChange(this.categoryId, this.previous, this.current);

  double get delta => current - previous;

  /// % thay đổi; null nếu kỳ trước bằng 0 (không chia được — "mới phát sinh").
  double? get percent => previous == 0 ? null : delta / previous * 100;
}

/// So sánh tháng đang xem với tháng trước.
class MonthComparison {
  final MonthTotals current;
  final MonthTotals previous;

  /// Tháng đang diễn ra thì chỉ so tới cùng ngày (VD 1→23 với 1→23 tháng
  /// trước) — so cả tháng trước với nửa tháng này thì lúc nào cũng "giảm".
  /// Null nếu so trọn tháng.
  final int? uptoDay;

  /// Các danh mục thay đổi nhiều nhất (theo giá trị tuyệt đối), lớn trước.
  final List<CategoryChange> biggestChanges;

  const MonthComparison({
    required this.current,
    required this.previous,
    required this.uptoDay,
    required this.biggestChanges,
  });

  static double? percentChange(double previous, double current) =>
      previous == 0 ? null : (current - previous) / previous * 100;

  double? get expensePercent => percentChange(previous.expense, current.expense);
  double? get incomePercent => percentChange(previous.income, current.income);
}

/// Tổng kết 1 năm.
class YearSummary {
  final int year;
  final double income;
  final double expense;
  final List<MonthTotals> months; // đủ 12 tháng, tháng 1 trước
  final Map<String, double> expenseByCategory;
  final Expense? largestExpense;

  /// Số tháng có phát sinh giao dịch — để tính trung bình không bị kéo
  /// xuống bởi các tháng chưa tới / chưa dùng app.
  final int activeMonths;

  const YearSummary({
    required this.year,
    required this.income,
    required this.expense,
    required this.months,
    required this.expenseByCategory,
    required this.largestExpense,
    required this.activeMonths,
  });

  double get net => income - expense;

  /// Tỷ lệ để dành = (thu − chi) / thu. Null nếu không có thu nhập.
  double? get savingsRate => income <= 0 ? null : net / income * 100;

  double get avgMonthlyExpense => activeMonths == 0 ? 0 : expense / activeMonths;

  MonthTotals? get mostExpensiveMonth {
    MonthTotals? best;
    for (final m in months) {
      if (m.expense > 0 && (best == null || m.expense > best.expense)) best = m;
    }
    return best;
  }
}

class Reports {
  Reports._();

  static bool _counts(Expense e) => e.countsAsIncomeOrExpense;

  /// Thu/chi của 1 tháng; [uptoDay] giới hạn tới hết ngày đó trong tháng.
  static MonthTotals monthTotals(
    Iterable<Expense> expenses,
    int period, {
    int? uptoDay,
  }) {
    final y = Recurrence.yearOf(period), m = Recurrence.monthOf(period);
    double income = 0, expense = 0;
    final byCat = <String, double>{};
    for (final e in expenses) {
      if (!_counts(e) || e.date.year != y || e.date.month != m) continue;
      if (uptoDay != null && e.date.day > uptoDay) continue;
      if (e.isIncome) {
        income += e.amount;
      } else {
        expense += e.amount;
        byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
      }
    }
    return MonthTotals(
      period: period,
      income: income,
      expense: expense,
      expenseByCategory: byCat,
    );
  }

  static MonthComparison compareWithPreviousMonth(
    Iterable<Expense> expenses,
    int period, {
    required DateTime now,
    int topChanges = 3,
  }) {
    final prevPeriod = Recurrence.previousPeriod(period);
    final ongoing = period == Recurrence.periodOf(now);
    final upto = ongoing ? now.day : null;

    // Tháng trước ngắn hơn (VD so 31/3 với tháng 2) thì cứ lấy trọn tháng trước
    final current = monthTotals(expenses, period, uptoDay: upto);
    final previous = monthTotals(expenses, prevPeriod, uptoDay: upto);

    final ids = {
      ...current.expenseByCategory.keys,
      ...previous.expenseByCategory.keys,
    };
    final changes = [
      for (final id in ids)
        CategoryChange(
          id,
          previous.expenseByCategory[id] ?? 0,
          current.expenseByCategory[id] ?? 0,
        ),
    ]
      ..removeWhere((c) => c.delta == 0)
      ..sort((a, b) => b.delta.abs().compareTo(a.delta.abs()));

    return MonthComparison(
      current: current,
      previous: previous,
      uptoDay: upto,
      biggestChanges: changes.take(topChanges).toList(),
    );
  }

  /// [count] tháng liên tiếp kết thúc ở [endPeriod], cũ trước.
  static List<MonthTotals> monthlySeries(
    Iterable<Expense> expenses,
    int endPeriod,
    int count,
  ) {
    final periods = <int>[];
    var p = endPeriod;
    for (var i = 0; i < count; i++) {
      periods.insert(0, p);
      p = Recurrence.previousPeriod(p);
    }
    final list = expenses.toList();
    return [for (final period in periods) monthTotals(list, period)];
  }

  /// Chi của 1 danh mục qua [count] tháng tới [endPeriod], cũ trước.
  static List<double> categorySeries(
    Iterable<Expense> expenses,
    String categoryId,
    int endPeriod,
    int count,
  ) =>
      monthlySeries(expenses, endPeriod, count)
          .map((m) => m.expenseByCategory[categoryId] ?? 0)
          .toList();

  static YearSummary yearSummary(Iterable<Expense> expenses, int year) {
    final list = expenses.where((e) => e.date.year == year).toList();
    final months = [
      for (var m = 1; m <= 12; m++) monthTotals(list, year * 100 + m),
    ];
    final byCat = <String, double>{};
    Expense? largest;
    for (final e in list) {
      if (!_counts(e) || e.isIncome) continue;
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
      if (largest == null || e.amount > largest.amount) largest = e;
    }
    return YearSummary(
      year: year,
      income: months.fold(0.0, (s, m) => s + m.income),
      expense: months.fold(0.0, (s, m) => s + m.expense),
      months: months,
      expenseByCategory: byCat,
      largestExpense: largest,
      activeMonths: months.where((m) => m.income > 0 || m.expense > 0).length,
    );
  }
}
