import 'package:flutter/material.dart';

/// Thông tin hiển thị của 1 danh mục thu/chi.
///
/// Dữ liệu thật nằm trong Isar (collection TransactionCategory). Lớp này là
/// bản "đã giải" để UI dùng: icon đã map ra IconData, màu đã ra Color.
class ExpenseCategory {
  final String id;
  final String name;
  final IconData icon;
  final Color color;

  /// Khóa icon trong [categoryIconOptions], dùng khi sửa danh mục.
  final String iconKey;
  final bool isIncome;
  final bool isDefault;
  final bool isHidden;

  const ExpenseCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.iconKey = 'other',
    this.isIncome = false,
    this.isDefault = false,
    this.isHidden = false,
  });
}

/// Mã danh mục dự phòng: giao dịch của danh mục bị xóa được chuyển về đây.
const String fallbackExpenseCategoryId = 'other';

/// Mã danh mục thu nhập mặc định.
const String defaultIncomeCategoryId = 'income';

/// Các icon người dùng được chọn cho danh mục.
///
/// Phải là danh sách const cố định: dựng IconData từ codePoint lúc chạy sẽ
/// làm `flutter build --release` báo lỗi tree-shaking font icon.
const Map<String, IconData> categoryIconOptions = {
  'food': Icons.restaurant,
  'coffee': Icons.local_cafe,
  'grocery': Icons.local_grocery_store,
  'transport': Icons.directions_car,
  'motorbike': Icons.two_wheeler,
  'fuel': Icons.local_gas_station,
  'shopping': Icons.shopping_bag,
  'clothes': Icons.checkroom,
  'entertainment': Icons.movie,
  'game': Icons.sports_esports,
  'travel': Icons.flight,
  'bills': Icons.receipt_long,
  'home': Icons.home,
  'electric': Icons.bolt,
  'water': Icons.water_drop,
  'phone': Icons.phone_android,
  'wifi': Icons.wifi,
  'health': Icons.favorite,
  'medical': Icons.medical_services,
  'sport': Icons.fitness_center,
  'beauty': Icons.spa,
  'education': Icons.school,
  'book': Icons.menu_book,
  'kid': Icons.child_care,
  'pet': Icons.pets,
  'gift': Icons.card_giftcard,
  'family': Icons.family_restroom,
  'charity': Icons.volunteer_activism,
  'income': Icons.account_balance_wallet,
  'salary': Icons.work,
  'bonus': Icons.emoji_events,
  'savings': Icons.savings,
  'invest': Icons.trending_up,
  'bank': Icons.account_balance,
  'other': Icons.more_horiz,
};

IconData iconForKey(String key) =>
    categoryIconOptions[key] ?? categoryIconOptions['other']!;

/// Bảng màu cho danh mục.
const List<Color> categoryColorOptions = [
  Color(0xFFFF6B6B),
  Color(0xFFF97316),
  Color(0xFFFFE66D),
  Color(0xFF84CC16),
  Color(0xFF34D399),
  Color(0xFF10B981),
  Color(0xFF4ECDC4),
  Color(0xFF60A5FA),
  Color(0xFF6366F1),
  Color(0xFFA78BFA),
  Color(0xFFF472B6),
  Color(0xFF94A3B8),
];

/// Danh mục có sẵn khi cài app. Dùng để seed database và làm dự phòng khi
/// registry chưa nạp (VD trong test).
const List<ExpenseCategory> defaultExpenseCategories = [
  ExpenseCategory(
    id: 'food',
    name: 'Ăn uống',
    icon: Icons.restaurant,
    iconKey: 'food',
    color: Color(0xFFFF6B6B),
    isDefault: true,
  ),
  ExpenseCategory(
    id: 'transport',
    name: 'Di chuyển',
    icon: Icons.directions_car,
    iconKey: 'transport',
    color: Color(0xFF4ECDC4),
    isDefault: true,
  ),
  ExpenseCategory(
    id: 'shopping',
    name: 'Mua sắm',
    icon: Icons.shopping_bag,
    iconKey: 'shopping',
    color: Color(0xFFFFE66D),
    isDefault: true,
  ),
  ExpenseCategory(
    id: 'entertainment',
    name: 'Giải trí',
    icon: Icons.movie,
    iconKey: 'entertainment',
    color: Color(0xFFA78BFA),
    isDefault: true,
  ),
  ExpenseCategory(
    id: 'bills',
    name: 'Hóa đơn',
    icon: Icons.receipt_long,
    iconKey: 'bills',
    color: Color(0xFF60A5FA),
    isDefault: true,
  ),
  ExpenseCategory(
    id: 'health',
    name: 'Sức khỏe',
    icon: Icons.favorite,
    iconKey: 'health',
    color: Color(0xFFF472B6),
    isDefault: true,
  ),
  ExpenseCategory(
    id: 'education',
    name: 'Học tập',
    icon: Icons.school,
    iconKey: 'education',
    color: Color(0xFF34D399),
    isDefault: true,
  ),
  ExpenseCategory(
    id: defaultIncomeCategoryId,
    name: 'Thu nhập',
    icon: Icons.account_balance_wallet,
    iconKey: 'income',
    color: Color(0xFF10B981),
    isIncome: true,
    isDefault: true,
  ),
  ExpenseCategory(
    id: fallbackExpenseCategoryId,
    name: 'Khác',
    icon: Icons.more_horiz,
    iconKey: 'other',
    color: Color(0xFF94A3B8),
    isDefault: true,
  ),
];

/// Danh mục mặc định không được ẩn: là nơi nhận giao dịch dự phòng.
const Set<String> protectedCategoryIds = {
  fallbackExpenseCategoryId,
  defaultIncomeCategoryId,
};

/// Bản sao danh mục trong bộ nhớ để tra cứu đồng bộ trong `build()`.
///
/// CategoryCubit nạp lại registry mỗi khi danh mục trong DB thay đổi. Widget
/// cần vẽ lại khi người dùng sửa danh mục thì phải `watch` CategoryCubit.
class CategoryRegistry {
  CategoryRegistry._();

  static Map<String, ExpenseCategory> _byId = {
    for (final c in defaultExpenseCategories) c.id: c,
  };
  static List<ExpenseCategory> _ordered = defaultExpenseCategories;

  static void replaceAll(List<ExpenseCategory> categories) {
    _ordered = List.unmodifiable(categories);
    _byId = {for (final c in categories) c.id: c};
  }

  /// Trả registry về danh mục mặc định (dùng trong test).
  static void reset() => replaceAll(defaultExpenseCategories);

  static List<ExpenseCategory> get all => _ordered;

  static ExpenseCategory? find(String id) => _byId[id];
}

/// Tra danh mục theo mã. Mã không tồn tại (VD 'transfer', hoặc danh mục đã
/// bị xóa) thì trả về danh mục "Khác".
ExpenseCategory getCategoryById(String id) {
  return CategoryRegistry.find(id) ??
      CategoryRegistry.find(fallbackExpenseCategoryId) ??
      defaultExpenseCategories.last;
}

/// Danh mục hiện cho người dùng chọn khi tạo giao dịch.
///
/// [keepId] vẫn được giữ trong danh sách dù đang ẩn, để khi sửa giao dịch cũ
/// thuộc danh mục đã ẩn thì chip đang chọn không biến mất.
List<ExpenseCategory> selectableCategories({
  required bool isIncome,
  String? keepId,
}) {
  return CategoryRegistry.all
      .where((c) => c.isIncome == isIncome && (!c.isHidden || c.id == keepId))
      .toList();
}
