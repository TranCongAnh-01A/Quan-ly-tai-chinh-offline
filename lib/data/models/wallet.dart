import 'package:isar_community/isar.dart';

part 'wallet.g.dart';

/// Ví / tài khoản chứa tiền (tiền mặt, ngân hàng, ví điện tử...).
///
/// Giao dịch trỏ tới ví bằng [key] (string) giống danh mục: ổn định qua
/// sao lưu/khôi phục, không phụ thuộc id tự tăng của Isar.
@collection
class Wallet {
  Id id = Isar.autoIncrement;

  /// 'cash' / 'bank' cho 2 ví mặc định (khớp FundingSource cũ),
  /// `w_<timestamp>` cho ví tự tạo.
  @Index(unique: true)
  late String key;

  late String name;

  /// Khóa icon trong walletIconOptions.
  late String iconKey;

  late int colorValue;

  /// Số dư lúc bắt đầu theo dõi ví trong app.
  double initialBalance = 0;

  int sortOrder = 0;

  /// Ví mặc định: không xóa được (giao dịch đời cũ trỏ ngầm tới nó).
  bool isDefault = false;

  /// Ví đã đóng: không hiện trong bộ chọn, số dư vẫn tính vào tổng tài sản.
  bool isArchived = false;
}
