import 'package:flutter/material.dart';

import '../../core/constants/wallets.dart';
import '../../logic/wallet/wallet_cubit.dart';

/// Chọn 1 ví dạng hàng chip cuộn ngang.
///
/// Ví đã đóng không hiện, trừ ví đang được chọn (sửa giao dịch cũ).
class WalletPicker extends StatelessWidget {
  final String selectedKey;
  final ValueChanged<String> onSelected;

  /// Ví không được chọn (VD ví nguồn khi đang chọn ví đích).
  final String? excludeKey;

  const WalletPicker({
    super.key,
    required this.selectedKey,
    required this.onSelected,
    this.excludeKey,
  });

  @override
  Widget build(BuildContext context) {
    context.watchWallets();
    final theme = Theme.of(context);
    final wallets = WalletRegistry.all
        .where((w) =>
            (!w.isArchived || w.key == selectedKey) && w.key != excludeKey)
        .toList();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final w in wallets)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(
                  w.icon,
                  size: 16,
                  color: w.key == selectedKey
                      ? w.color
                      : theme.colorScheme.onSurfaceVariant,
                ),
                label: Text(w.name),
                selected: w.key == selectedKey,
                onSelected: (_) => onSelected(w.key),
                showCheckmark: false,
                selectedColor: w.color.withValues(alpha: 0.15),
                backgroundColor: theme.colorScheme.surface,
                side: BorderSide(
                  color: w.key == selectedKey
                      ? w.color
                      : theme.colorScheme.outline.withValues(alpha: 0.5),
                ),
                labelStyle: TextStyle(
                  color: w.key == selectedKey
                      ? w.color
                      : theme.colorScheme.onSurfaceVariant,
                  fontWeight: w.key == selectedKey
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dòng nhỏ "icon + tên ví", dùng trong danh sách giao dịch.
class WalletLabel extends StatelessWidget {
  final String walletKey;
  final TextStyle? style;

  const WalletLabel({super.key, required this.walletKey, this.style});

  @override
  Widget build(BuildContext context) {
    context.watchWallets();
    final theme = Theme.of(context);
    final wallet = getWalletByKey(walletKey);
    final color = theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(wallet.icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            wallet.name,
            style: style ?? theme.textTheme.bodySmall?.copyWith(color: color),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
