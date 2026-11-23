import '../../data/models/fixed_expense.dart';

/// Logic kỳ hạn hằng tháng của khoản cố định.
///
/// "Kỳ" (period) mã hóa thành số nguyên năm*100 + tháng, VD 202611 = 11/2026,
/// so sánh lớn/nhỏ là đúng thứ tự thời gian.
class Recurrence {
  Recurrence._();

  static int periodOf(DateTime date) => date.year * 100 + date.month;

  static int yearOf(int period) => period ~/ 100;
  static int monthOf(int period) => period % 100;

  static int nextPeriod(int period) {
    final y = yearOf(period), m = monthOf(period);
    return m == 12 ? (y + 1) * 100 + 1 : y * 100 + m + 1;
  }

  static int previousPeriod(int period) {
    final y = yearOf(period), m = monthOf(period);
    return m == 1 ? (y - 1) * 100 + 12 : y * 100 + m - 1;
  }

  /// Ngày đến hạn của kỳ. Hạn ngày 31 mà tháng chỉ có 30 ngày (hoặc tháng 2)
  /// thì là ngày cuối tháng — không nhảy sang tháng sau.
  static DateTime dueDate(int dueDay, int period) {
    final y = yearOf(period), m = monthOf(period);
    final lastDay = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, dueDay.clamp(1, lastDay));
  }

  /// Kỳ đầu tiên còn chưa xử lý (chưa trả, chưa bỏ qua).
  ///
  /// Khoản mới tạo thì bắt đầu từ tháng tạo.
  static int firstUnhandledPeriod(FixedExpense f) {
    final handled = f.lastHandledPeriod;
    if (handled != null) return nextPeriod(handled);
    return periodOf(f.createdAt);
  }

  /// Kỳ đang chờ người dùng xác nhận (đã tới hoặc quá hạn mà chưa xử lý).
  /// Null nếu khoản không lặp hoặc chưa tới hạn.
  ///
  /// Nếu để quá nhiều kỳ, trả về kỳ CŨ NHẤT: xác nhận/bỏ qua từng kỳ một để
  /// không kỳ nào bị trừ tiền mà người dùng không biết.
  static int? pendingPeriod(FixedExpense f, DateTime now) {
    final day = f.dueDay;
    if (day == null) return null;
    final period = firstUnhandledPeriod(f);
    final today = DateTime(now.year, now.month, now.day);
    return dueDate(day, period).isAfter(today) ? null : period;
  }

  /// Số kỳ đang chờ xác nhận (để hiện "quá hạn 2 kỳ").
  static int pendingCount(FixedExpense f, DateTime now) {
    final day = f.dueDay;
    if (day == null) return 0;
    final today = DateTime(now.year, now.month, now.day);
    var count = 0;
    var period = firstUnhandledPeriod(f);
    // Giới hạn để dữ liệu hỏng (kỳ quá xa trong quá khứ) không lặp vô tận
    while (count < 120 && !dueDate(day, period).isAfter(today)) {
      count++;
      period = nextPeriod(period);
    }
    return count;
  }

  /// Các ngày đến hạn sắp tới (sau [now]) để hẹn thông báo nhắc.
  static List<DateTime> upcomingDueDates(
    FixedExpense f,
    DateTime now, {
    int count = 3,
  }) {
    final day = f.dueDay;
    if (day == null) return const [];
    final today = DateTime(now.year, now.month, now.day);

    final result = <DateTime>[];
    var period = firstUnhandledPeriod(f);
    final current = periodOf(now);
    if (period < current) period = current;
    var guard = 0;
    while (result.length < count && guard++ < 24) {
      final due = dueDate(day, period);
      if (!due.isBefore(today)) result.add(due);
      period = nextPeriod(period);
    }
    return result;
  }

  /// Kỳ coi như "đã xử lý" khi vừa bật lặp hằng tháng.
  ///
  /// Tạo "Tiền nhà ngày 5" vào ngày 25 thì kỳ tháng này đã qua hạn — gần như
  /// chắc người dùng đã trả rồi, nên bắt đầu nhắc từ tháng sau. Còn tạo trước
  /// hạn thì nhắc ngay kỳ tháng này.
  static int initialHandledPeriod(int dueDay, DateTime now) {
    final current = periodOf(now);
    final today = DateTime(now.year, now.month, now.day);
    return dueDate(dueDay, current).isBefore(today)
        ? current
        : previousPeriod(current);
  }

  /// "Tháng 11/2026"
  static String label(int period) => 'Tháng ${monthOf(period)}/${yearOf(period)}';
}
