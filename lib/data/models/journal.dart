import 'package:isar_community/isar.dart';

part 'journal.g.dart';

/// Bảng ghi chú — lưu trữ các ghi chú cá nhân của người dùng.
@collection
class Journal {
  Id id = Isar.autoIncrement;

  /// Tiêu đề ghi chú (có thể để trống)
  String? title;

  /// Nội dung ghi chú
  late String content;

  /// Ngày tạo ghi chú
  @Index()
  late DateTime date;

  /// Cảm xúc trong ngày, 1 (rất tệ) → 5 (rất vui). Null = không chọn.
  /// Dùng để đối chiếu tâm trạng với chi tiêu (xem MoodInsight).
  int? mood;
}
