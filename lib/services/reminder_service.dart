import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/currency_formatter.dart';
import '../core/utils/recurrence.dart';
import '../data/models/fixed_expense.dart';

/// Hẹn thông báo nhắc khoản cố định đến hạn.
///
/// Thông báo CHỈ nhắc. Tiền chỉ bị trừ khi người dùng mở app và bấm xác
/// nhận — xem FixedExpenseRepository.executeFixedExpense.
///
/// Không chạy nền được (không có WorkManager), nên mỗi lần danh sách khoản cố
/// định thay đổi hoặc mở app thì hẹn lại toàn bộ: vài kỳ sắp tới cho mỗi
/// khoản, mỗi kỳ 1 thông báo lúc [remindHour] giờ sáng ngày đến hạn.
class ReminderService {
  ReminderService._();
  static final ReminderService instance = ReminderService._();

  static const int remindHour = 8;

  /// Số kỳ hẹn trước cho mỗi khoản: lỡ không mở app vài tháng vẫn được nhắc.
  static const int periodsAhead = 3;

  static const String _channelId = 'fixed_expense_due';

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// Chỉ Android/iOS có thông báo hẹn giờ; nền tảng khác (Windows, test)
  /// thì mọi hàm là no-op.
  bool get _supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> _ensureInitialized() async {
    if (_initialized || !_supported) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/launcher_icon'),
        // Xin quyền lúc người dùng bật nhắc, không phải lúc mở app
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _initialized = true;
  }

  /// Xin quyền gửi thông báo (Android 13+, iOS). Trả về false nếu bị từ chối.
  Future<bool> requestPermission() async {
    if (!_supported) return true;
    await _ensureInitialized();
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? true;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, sound: true) ?? true;
  }

  /// Hủy mọi lịch nhắc cũ rồi hẹn lại theo danh sách hiện tại.
  Future<void> rescheduleAll(List<FixedExpense> templates) async {
    if (!_supported) return;
    try {
      await _ensureInitialized();
      // App không có thông báo hẹn giờ nào khác nên hủy hết là an toàn
      await _plugin.cancelAllPendingNotifications();

      final now = DateTime.now();
      for (final plan in planReminders(templates, now)) {
        await _plugin.zonedSchedule(
          id: plan.id,
          // Đổi giờ địa phương sang UTC: đúng thời điểm mà không cần nạp
          // cơ sở dữ liệu múi giờ
          scheduledDate: tz.TZDateTime.from(plan.at, tz.UTC),
          title: plan.title,
          body: plan.body,
          payload: 'fixed:${plan.templateId}',
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              'Nhắc khoản cố định',
              channelDescription:
                  'Nhắc khi khoản chi cố định đến hạn để bạn xác nhận',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(),
          ),
        );
      }
    } catch (e) {
      // Hẹn thông báo lỗi không được làm hỏng việc lưu khoản cố định
      debugPrint('Reschedule reminders ERROR: $e');
    }
  }

  /// Danh sách thông báo cần hẹn — tách riêng để test không cần plugin.
  @visibleForTesting
  static List<ReminderPlan> planReminders(
    List<FixedExpense> templates,
    DateTime now,
  ) {
    final plans = <ReminderPlan>[];
    for (final t in templates) {
      if (!t.remind || t.dueDay == null) continue;
      final dates =
          Recurrence.upcomingDueDates(t, now, count: periodsAhead);
      for (var i = 0; i < dates.length; i++) {
        final d = dates[i];
        final at = DateTime(d.year, d.month, d.day, remindHour);
        if (!at.isAfter(now)) continue;
        plans.add(ReminderPlan(
          // Mỗi khoản giữ 1 dải id riêng
          id: t.id * 10 + i,
          templateId: t.id,
          at: at,
          title: 'Đến hạn: ${t.title}',
          body: '${formatVND(t.amount)} · Mở app để xác nhận đã trả',
        ));
      }
    }
    return plans;
  }
}

class ReminderPlan {
  final int id;
  final int templateId;
  final DateTime at;
  final String title;
  final String body;

  const ReminderPlan({
    required this.id,
    required this.templateId,
    required this.at,
    required this.title,
    required this.body,
  });
}
