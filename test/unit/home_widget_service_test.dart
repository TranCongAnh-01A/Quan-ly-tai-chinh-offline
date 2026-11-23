import 'package:flutter_test/flutter_test.dart';
import 'package:mone_jour/data/models/expense.dart';
import 'package:mone_jour/services/home_widget_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Expense tx(int day, double amount, {bool isIncome = false, bool isDebt = false}) =>
    Expense()
      ..amount = amount
      ..category = 'food'
      ..date = DateTime(2026, 11, day, 10)
      ..isIncome = isIncome
      ..isDebt = isDebt
      ..createdAt = DateTime(2026, 11, day);

void main() {
  final now = DateTime(2026, 11, 23, 15);
  final data = [
    tx(23, 35000),
    tx(23, 52000),
    tx(23, 5000000, isIncome: true),
    tx(23, 300000, isDebt: true),
    tx(10, 1000000),
  ];

  test('Chỉ tính khoản chi thật của hôm nay và tháng này', () {
    final p = HomeWidgetService.buildPayload(
        monthExpenses: data, now: now, showAmounts: true);
    expect(p['today_amount'], '87.000 ₫');
    expect(p['today_caption'], 'Đã chi hôm nay · 2 khoản');
    expect(p['month_line'], 'Tháng 11: 1.087.000 ₫');
    expect(p['data_date'], '2026-11-23');
    expect(p['data_month'], '2026-11');
  });

  test('Che số tiền thì không lộ bất kỳ con số nào', () {
    final p = HomeWidgetService.buildPayload(
        monthExpenses: data, now: now, showAmounts: false);
    expect(p['show_amounts'], '0');
    // Số tháng ("Tháng 11") thì được hiện; số tiền và số khoản thì không
    for (final key in ['today_amount', 'today_caption', 'month_line']) {
      expect(p[key], isNot(contains('₫')), reason: key);
      expect(p[key], isNot(contains('000')), reason: key);
      expect(p[key], isNot(contains('khoản')), reason: key);
    }
  });

  test('Mặc định: có PIN thì che, không PIN thì hiện; chọn tay thì theo lựa chọn',
      () async {
    SharedPreferences.setMockInitialValues({});
    var prefs = await SharedPreferences.getInstance();
    expect(HomeWidgetService.showAmounts(prefs, pinEnabled: true), isFalse);
    expect(HomeWidgetService.showAmounts(prefs, pinEnabled: false), isTrue);

    SharedPreferences.setMockInitialValues(
        {HomeWidgetService.showAmountsKey: true});
    prefs = await SharedPreferences.getInstance();
    expect(HomeWidgetService.showAmounts(prefs, pinEnabled: true), isTrue);
  });
}
