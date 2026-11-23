import 'package:flutter_test/flutter_test.dart';
import 'package:mone_jour/core/utils/mood.dart';
import 'package:mone_jour/data/models/expense.dart';
import 'package:mone_jour/data/models/journal.dart';

Journal note(int day, int? mood) => Journal()
  ..content = 'x'
  ..date = DateTime(2026, 11, day, 21)
  ..mood = mood;

Expense spend(int day, double amount,
        {bool isIncome = false, bool isTransfer = false, bool isDebt = false}) =>
    Expense()
      ..amount = amount
      ..category = 'food'
      ..date = DateTime(2026, 11, day, 12)
      ..isIncome = isIncome
      ..isTransfer = isTransfer
      ..isDebt = isDebt
      ..createdAt = DateTime(2026, 11, day);

void main() {
  test('dailySpending chỉ tính khoản chi thật', () {
    final m = dailySpending([
      spend(1, 100000),
      spend(1, 50000),
      spend(1, 999, isIncome: true),
      spend(1, 999, isTransfer: true),
      spend(1, 999, isDebt: true),
    ]);
    expect(m[DateTime(2026, 11, 1)], 150000);
  });

  test('Ngày buồn chi nhiều hơn → nêu đúng phần trăm', () {
    final journals = [
      note(1, 1), note(2, 2), note(3, 1), // buồn
      note(4, 5), note(5, 4), note(6, 4), // vui
      note(7, null), // không chọn cảm xúc → bỏ qua
    ];
    final expenses = [
      spend(1, 300000), spend(2, 300000), spend(3, 300000),
      spend(4, 200000), spend(5, 200000), // ngày 6 không chi → tính 0
      spend(7, 5000000),
    ];
    final i = MoodInsight.compute(journals, expenses);
    expect(i.lowDays, 3);
    expect(i.lowAvg, 300000);
    expect(i.highDays, 3);
    expect(i.highAvg, closeTo(400000 / 3, 0.01));
    expect(i.lowVsHighPercent.round(), 125);
    expect(i.message, contains('nhiều hơn khoảng 125%'));
  });

  test('Chưa đủ 3 ngày mỗi nhóm thì không kết luận', () {
    final i = MoodInsight.compute(
      [note(1, 1), note(2, 1), note(3, 5), note(4, 5), note(5, 5)],
      [spend(1, 100000)],
    );
    expect(i.message, isNull);
  });

  test('Nhiều ghi chú 1 ngày: lấy trung bình cảm xúc', () {
    // 1 và 5 → TB 3 = bình thường, không vào nhóm nào
    final i = MoodInsight.compute([note(1, 1), note(1, 5)], const []);
    expect(i.lowDays + i.highDays, 0);
  });

  test('Chênh lệch nhỏ thì báo không ảnh hưởng', () {
    final i = MoodInsight.compute(
      [note(1, 1), note(2, 1), note(3, 1), note(4, 5), note(5, 5), note(6, 5)],
      [
        spend(1, 100000), spend(2, 100000), spend(3, 100000),
        spend(4, 95000), spend(5, 95000), spend(6, 95000),
      ],
    );
    expect(i.message, contains('gần như không ảnh hưởng'));
  });
}
