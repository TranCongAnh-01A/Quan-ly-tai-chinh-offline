import 'package:isar_community/isar.dart';

part 'transaction_category.g.dart';

/// Danh mục thu/chi do người dùng quản lý (gồm cả danh mục mặc định).
///
/// Không đặt tên `Category` vì trùng với annotation `Category` mà
/// `package:flutter/foundation.dart` export ra.
///
/// Giao dịch, hạn mức và khoản cố định trỏ tới danh mục bằng [key] (string)
/// chứ không bằng [id]: dữ liệu cũ đã lưu sẵn các key như 'food', 'bills',
/// nên giữ string thì không phải migrate gì cả.
@collection
class TransactionCategory {
  Id id = Isar.autoIncrement;

  /// Mã danh mục, duy nhất. Danh mục mặc định dùng mã cố định ('food'...),
  /// danh mục tự tạo dùng `c_<timestamp>`.
  @Index(unique: true)
  late String key;

  late String name;

  /// Khóa icon trong [categoryIconOptions]. Không lưu codePoint vì dựng
  /// IconData không phải const sẽ làm hỏng tree-shaking font icon ở bản release.
  late String iconKey;

  /// Màu dạng ARGB 32-bit.
  late int colorValue;

  /// Danh mục thu (true) hay chi (false).
  bool isIncome = false;

  /// Thứ tự hiển thị, nhỏ đứng trước.
  int sortOrder = 0;

  /// Danh mục có sẵn của app: được đổi tên/icon/màu, được ẩn, không được xóa.
  bool isDefault = false;

  /// Ẩn khỏi bộ chọn khi thêm giao dịch mới. Giao dịch cũ vẫn hiển thị đúng.
  bool isHidden = false;
}
