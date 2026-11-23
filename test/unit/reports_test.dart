import 'package:flutter_test/flutter_test.dart';
import 'package:mone_jour/core/utils/reports.dart';
import 'package:mone_jour/data/models/expense.dart';

Expense tx(DateTime date, double amount,
        {String category = 'food',
        bool isIncome = false,
        bool isTransfer = false,
        bool isDebt = false}) =>
    Expense()
      ..amount = amount
      ..category = category
      ..date = date
      ..isIncome = isIncome
      ..isTransfer = isTransfer
      ..isDebt = isDebt
      ..createdAt = date;

void main() {
  final data = [
    tx(DateTime(2026, 10, 5), 100000),
    tx(DateTime(2026, 10, 20), 400000), // sau ngày 10 → loại khi so tới ngày 10
    tx(DateTime(2026, 10, 3), 200000, category: 'transport'),
    tx(DateTime(2026, 10, 1), 10000000, isIncome: true, category: 'income'),
    tx(DateTime(2026, 11, 2), 300000),
    tx(DateTime(2026, 11, 8), 50000, category: 'shopping'),
    tx(DateTime(2026, 11, 9), 999999, isTransfer: true),
    tx(DateTime(2026, 11, 9), 888888, isDebt: true),
  ];

  test('monthTotals bỏ chuyển tiền và vay nợ', () {
    final m = Reports.monthTotals(data, 202611);
    expect(m.expense, 350000);
    expect(m.expenseByCategory, {'food': 300000, 'shopping': 50000});
  });

  test('Tháng đang diễn ra: so tới cùng ngày với tháng trước', () {
    final c = Reports.compareWithPreviousMonth(data, 202611,
        now: DateTime(2026, 11, 10));
    expect(c.uptoDay, 10);
    expect(c.previous.expense, 300000); // 100k food + 200k transport
    expect(c.current.expense, 350000);
    expect(c.expensePercent!.round(), 17);
    expect(c.incomePercent, -100);

    // food +200k và transport −200k bằng nhau về độ lớn → cùng đứng đầu
    expect(c.biggestChanges.take(2).map((x) => x.categoryId).toSet(),
        {'food', 'transport'});
    expect(c.biggestChanges.last.categoryId, 'shopping');
    final transport =
        c.biggestChanges.firstWhere((x) => x.categoryId == 'transport');
    expect(transport.delta, -200000);
    final food = c.biggestChanges.firstWhere((x) => x.categoryId == 'food');
    expect(food.delta, 200000);
    final shop = c.biggestChanges.firstWhere((x) => x.categoryId == 'shopping');
    expect(shop.percent, isNull, reason: 'Tháng trước = 0 → mới phát sinh');
  });

  test('Tháng đã qua: so trọn tháng', () {
    final c = Reports.compareWithPreviousMonth(data, 202611,
        now: DateTime(2026, 12, 15));
    expect(c.uptoDay, isNull);
    expect(c.previous.expense, 700000);
  });

  test('monthlySeries qua năm, cũ trước', () {
    final s = Reports.monthlySeries(data, 202602, 6);
    expect(s.map((m) => m.period), [202509, 202510, 202511, 202512, 202601, 202602]);
    final s2 = Reports.monthlySeries(data, 202611, 2);
    expect(s2.map((m) => m.expense), [700000, 350000]);
  });

  test('categorySeries', () {
    expect(Reports.categorySeries(data, 'food', 202611, 3), [0, 500000, 300000]);
  });

  test('yearSummary: tỷ lệ để dành, tháng chi nhiều nhất, TB theo tháng có dùng', () {
    final y = Reports.yearSummary(data, 2026);
    expect(y.income, 10000000);
    expect(y.expense, 1050000);
    expect(y.savingsRate!.round(), 90);
    expect(y.mostExpensiveMonth!.period, 202610);
    expect(y.activeMonths, 2);
    expect(y.avgMonthlyExpense, 525000);
    expect(y.largestExpense!.amount, 400000,
        reason: 'Chuyển tiền / vay nợ không tính là khoản chi lớn nhất');
    expect(y.months.length, 12);
  });

  test('Không có thu nhập thì không có tỷ lệ để dành', () {
    expect(Reports.yearSummary([tx(DateTime(2026, 1, 1), 1)], 2026).savingsRate,
        isNull);
  });
}
