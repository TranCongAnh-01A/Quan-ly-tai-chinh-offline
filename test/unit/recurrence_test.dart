import 'package:flutter_test/flutter_test.dart';
import 'package:mone_jour/core/utils/recurrence.dart';
import 'package:mone_jour/data/models/fixed_expense.dart';
import 'package:mone_jour/services/reminder_service.dart';

FixedExpense template({
  int id = 1,
  int? dueDay = 5,
  int? lastHandled,
  DateTime? createdAt,
  bool remind = true,
}) =>
    FixedExpense()
      ..id = id
      ..title = 'Tiền nhà'
      ..amount = 3000000
      ..categoryId = 'bills'
      ..createdAt = createdAt ?? DateTime(2026, 1, 1)
      ..dueDay = dueDay
      ..remind = remind
      ..lastHandledPeriod = lastHandled;

void main() {
  group('Kỳ (period)', () {
    test('Chuyển năm khi sang tháng sau / tháng trước', () {
      expect(Recurrence.nextPeriod(202612), 202701);
      expect(Recurrence.previousPeriod(202701), 202612);
      expect(Recurrence.periodOf(DateTime(2026, 3, 9)), 202603);
    });

    test('Hạn ngày 31 rơi vào ngày cuối tháng ngắn, không nhảy tháng', () {
      expect(Recurrence.dueDate(31, 202602), DateTime(2026, 2, 28));
      expect(Recurrence.dueDate(31, 202802), DateTime(2028, 2, 29)); // năm nhuận
      expect(Recurrence.dueDate(31, 202604), DateTime(2026, 4, 30));
      expect(Recurrence.dueDate(15, 202604), DateTime(2026, 4, 15));
    });
  });

  group('Chờ xác nhận', () {
    test('Khoản không lặp không bao giờ chờ xác nhận', () {
      expect(
        Recurrence.pendingPeriod(template(dueDay: null), DateTime(2026, 11, 30)),
        isNull,
      );
    });

    test('Trước hạn thì chưa chờ, tới hạn (kể cả đúng ngày) thì chờ', () {
      final t = template(lastHandled: 202610);
      expect(Recurrence.pendingPeriod(t, DateTime(2026, 11, 4)), isNull);
      expect(Recurrence.pendingPeriod(t, DateTime(2026, 11, 5, 0, 1)), 202611);
      expect(Recurrence.pendingPeriod(t, DateTime(2026, 11, 20)), 202611);
    });

    test('Đã xử lý kỳ này thì hết chờ cho tới hạn tháng sau', () {
      final t = template(lastHandled: 202611);
      expect(Recurrence.pendingPeriod(t, DateTime(2026, 11, 30)), isNull);
      expect(Recurrence.pendingPeriod(t, DateTime(2026, 12, 5)), 202612);
    });

    test('Bỏ lỡ nhiều tháng: trả về kỳ CŨ NHẤT và đếm đủ số kỳ', () {
      final t = template(lastHandled: 202608);
      final now = DateTime(2026, 11, 10);
      expect(Recurrence.pendingPeriod(t, now), 202609);
      expect(Recurrence.pendingCount(t, now), 3); // 9, 10, 11
    });

    test('Khoản chưa từng xử lý bắt đầu từ tháng tạo', () {
      final t = template(createdAt: DateTime(2026, 11, 1));
      expect(Recurrence.pendingPeriod(t, DateTime(2026, 11, 6)), 202611);
    });
  });

  group('initialHandledPeriod (vừa bật lặp)', () {
    test('Tạo SAU hạn tháng này → bắt đầu nhắc từ tháng sau', () {
      final handled = Recurrence.initialHandledPeriod(5, DateTime(2026, 11, 25));
      expect(handled, 202611);
      final t = template(lastHandled: handled);
      expect(Recurrence.pendingPeriod(t, DateTime(2026, 11, 26)), isNull);
    });

    test('Tạo TRƯỚC hoặc ĐÚNG ngày hạn → nhắc ngay kỳ tháng này', () {
      expect(Recurrence.initialHandledPeriod(25, DateTime(2026, 11, 10)), 202610);
      expect(Recurrence.initialHandledPeriod(10, DateTime(2026, 11, 10)), 202610);
    });

    test('Tháng 1 thì kỳ trước là tháng 12 năm trước', () {
      expect(Recurrence.initialHandledPeriod(20, DateTime(2027, 1, 3)), 202612);
    });
  });

  group('Lịch nhắc', () {
    test('Hẹn các kỳ sắp tới, bỏ qua kỳ đã xử lý', () {
      final t = template(lastHandled: 202611);
      expect(
        Recurrence.upcomingDueDates(t, DateTime(2026, 11, 20)),
        [DateTime(2026, 12, 5), DateTime(2027, 1, 5), DateTime(2027, 2, 5)],
      );
    });

    test('Kỳ hiện tại chưa tới hạn thì vẫn được hẹn', () {
      final t = template(lastHandled: 202610);
      expect(
        Recurrence.upcomingDueDates(t, DateTime(2026, 11, 2)).first,
        DateTime(2026, 11, 5),
      );
    });

    test('planReminders: 8h sáng, bỏ khoản tắt nhắc và giờ đã qua', () {
      final now = DateTime(2026, 11, 5, 9); // đã qua 8h ngày hạn
      final plans = ReminderService.planReminders([
        template(id: 1, lastHandled: 202610),
        template(id: 2, remind: false, lastHandled: 202610),
        template(id: 3, dueDay: null),
      ], now);

      expect(plans.every((p) => p.templateId == 1), isTrue);
      expect(plans.map((p) => p.at), [
        // 5/11 8h đã qua nên không hẹn
        DateTime(2026, 12, 5, 8),
        DateTime(2027, 1, 5, 8),
      ]);
      expect(plans.map((p) => p.id).toSet().length, plans.length,
          reason: 'id thông báo không được trùng');
    });
  });
}
