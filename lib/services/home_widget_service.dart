import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/currency_formatter.dart';
import '../data/models/expense.dart';
import '../data/repositories/expense_repository.dart';

/// Đẩy số liệu ra widget màn hình chính (Android).
///
/// Widget nằm NGOÀI khóa PIN của app: ai cầm máy cũng thấy. Vì vậy khi người
/// dùng đã bật PIN, mặc định widget che số tiền; muốn hiện thì bật trong
/// Cài đặt (lưu ở [showAmountsKey]).
class HomeWidgetService {
  HomeWidgetService._();

  static const String androidProvider =
      'com.monejour.mone_jour.SpendingWidgetProvider';

  static const String showAmountsKey = 'widget_show_amounts';

  /// Uri widget gửi khi bấm nút "+" (xem SpendingWidgetProvider.kt).
  static const String addUri = 'monejour://add';

  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// Người dùng chưa chọn thì: có PIN → che, không PIN → hiện.
  static bool showAmounts(SharedPreferences prefs, {required bool pinEnabled}) =>
      prefs.getBool(showAmountsKey) ?? !pinEnabled;

  /// Dữ liệu hiển thị — tách riêng để test không cần plugin.
  @visibleForTesting
  static Map<String, String> buildPayload({
    required Iterable<Expense> monthExpenses,
    required DateTime now,
    required bool showAmounts,
  }) {
    double today = 0, month = 0;
    var todayCount = 0;
    for (final e in monthExpenses) {
      if (e.isIncome || !e.countsAsIncomeOrExpense) continue;
      if (e.date.year != now.year || e.date.month != now.month) continue;
      month += e.amount;
      if (e.date.day == now.day) {
        today += e.amount;
        todayCount++;
      }
    }
    const hidden = '••••••';
    String two(int n) => n.toString().padLeft(2, '0');
    return {
      // Widget tự so ngày: qua ngày/tháng mới mà chưa mở app thì hiện 0
      // thay vì số của hôm qua (xem SpendingWidgetProvider.kt)
      'data_date': '${now.year}-${two(now.month)}-${two(now.day)}',
      'data_month': '${now.year}-${two(now.month)}',
      'show_amounts': showAmounts ? '1' : '0',
      'today_amount': showAmounts ? formatVND(today) : hidden,
      'today_caption': showAmounts
          ? (todayCount == 0
              ? 'Chưa chi gì hôm nay'
              : 'Đã chi hôm nay · $todayCount khoản')
          : 'Đã chi hôm nay',
      'month_line': 'Tháng ${now.month}: ${showAmounts ? formatVND(month) : hidden}',
    };
  }

  /// Tính lại và vẽ lại widget. Lỗi không được làm hỏng app.
  static Future<void> sync({required bool showAmounts}) async {
    if (!supported) return;
    try {
      final now = DateTime.now();
      final expenses = await ExpenseRepository().getByMonth(now.year, now.month);
      final payload = buildPayload(
        monthExpenses: expenses,
        now: now,
        showAmounts: showAmounts,
      );
      for (final entry in payload.entries) {
        await HomeWidget.saveWidgetData<String>(entry.key, entry.value);
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: androidProvider);
    } catch (e) {
      debugPrint('Home widget sync ERROR: $e');
    }
  }
}
