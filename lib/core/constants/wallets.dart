import 'package:flutter/material.dart';

import '../../data/models/expense.dart' show bankWalletKey, cashWalletKey;

/// Thông tin hiển thị của 1 ví.
class WalletInfo {
  final String key;
  final String name;
  final IconData icon;
  final String iconKey;
  final Color color;
  final double initialBalance;
  final bool isDefault;
  final bool isArchived;

  const WalletInfo({
    required this.key,
    required this.name,
    required this.icon,
    required this.iconKey,
    required this.color,
    this.initialBalance = 0,
    this.isDefault = false,
    this.isArchived = false,
  });
}

/// Icon cho ví — danh sách const cố định (xem lý do ở categoryIconOptions).
const Map<String, IconData> walletIconOptions = {
  'cash': Icons.payments,
  'wallet': Icons.account_balance_wallet,
  'bank': Icons.account_balance,
  'card': Icons.credit_card,
  'ewallet': Icons.phone_iphone,
  'qr': Icons.qr_code_2,
  'savings': Icons.savings,
  'invest': Icons.trending_up,
  'gold': Icons.diamond,
  'safe': Icons.lock,
};

IconData walletIconForKey(String key) =>
    walletIconOptions[key] ?? walletIconOptions['wallet']!;

const List<WalletInfo> defaultWallets = [
  WalletInfo(
    key: cashWalletKey,
    name: 'Tiền mặt',
    icon: Icons.payments,
    iconKey: 'cash',
    color: Color(0xFF10B981),
    isDefault: true,
  ),
  WalletInfo(
    key: bankWalletKey,
    name: 'Tài khoản',
    icon: Icons.account_balance,
    iconKey: 'bank',
    color: Color(0xFF60A5FA),
    isDefault: true,
  ),
];

/// Bản sao ví trong bộ nhớ để tra cứu đồng bộ trong build() — cùng cơ chế
/// với CategoryRegistry. Widget hiển thị tên ví gọi `context.watchWallets()`.
class WalletRegistry {
  WalletRegistry._();

  static Map<String, WalletInfo> _byKey = {
    for (final w in defaultWallets) w.key: w,
  };
  static List<WalletInfo> _ordered = defaultWallets;

  static void replaceAll(List<WalletInfo> wallets) {
    _ordered = List.unmodifiable(wallets);
    _byKey = {for (final w in wallets) w.key: w};
  }

  static void reset() => replaceAll(defaultWallets);

  static List<WalletInfo> get all => _ordered;

  /// Ví còn dùng (chưa đóng) — cho bộ chọn.
  static List<WalletInfo> get active =>
      _ordered.where((w) => !w.isArchived).toList();
}

/// Tra ví theo mã. Mã lạ (ví đã xóa) → ví giả có tên "Ví đã xóa" để giao
/// dịch vẫn hiển thị được.
WalletInfo getWalletByKey(String key) {
  return WalletRegistry._byKey[key] ??
      WalletInfo(
        key: key,
        name: 'Ví đã xóa',
        icon: Icons.help_outline,
        iconKey: 'wallet',
        color: const Color(0xFF94A3B8),
      );
}

/// Ví được chọn sẵn khi tạo giao dịch: ví đầu tiên còn dùng.
String defaultWalletKey() {
  final active = WalletRegistry.active;
  return active.isNotEmpty ? active.first.key : cashWalletKey;
}
