import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/wallets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/wallet_balance.dart';
import '../../../data/repositories/expense_repository.dart';
import '../../../logic/expense/expense_cubit.dart';
import '../../../logic/expense/expense_state.dart';
import '../../../logic/wallet/wallet_cubit.dart';
import 'wallet_editor_sheet.dart';

/// Thẻ trong Cài đặt dẫn tới màn quản lý ví.
class WalletsSettingsCard extends StatelessWidget {
  const WalletsSettingsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = context.select<WalletCubit, int>(
      (c) => c.state.active.length,
    );
    return Container(
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: ListTile(
        leading: Icon(Icons.account_balance_wallet_rounded,
            color: theme.colorScheme.primary),
        title: Text(
          'Ví và tài khoản',
          style: theme.textTheme.bodyLarge
              ?.copyWith(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          '$count ví đang dùng · thêm ví, số dư ban đầu',
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const WalletManagementScreen()),
        ),
      ),
    );
  }
}

class WalletManagementScreen extends StatefulWidget {
  const WalletManagementScreen({super.key});

  @override
  State<WalletManagementScreen> createState() => _WalletManagementScreenState();
}

class _WalletManagementScreenState extends State<WalletManagementScreen> {
  /// Số dư HIỆN TẠI (tới hôm nay), không phụ thuộc tháng đang xem ở Trang chủ.
  Map<String, double> _balances = const {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final all = await ExpenseRepository()
        .getByDateRange(DateTime(1970), DateTime.now().add(const Duration(days: 36500)));
    if (!mounted) return;
    setState(() {
      _balances = computeWalletBalances(all, WalletRegistry.all);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wallets = context.watch<WalletCubit>().state.wallets;
    final total = _balances.values.fold(0.0, (a, b) => a + b);

    return MultiBlocListener(
      listeners: [
        // Giao dịch hoặc ví đổi → tính lại số dư
        BlocListener<ExpenseCubit, ExpenseState>(
          listener: (_, __) => _refresh(),
        ),
        BlocListener<WalletCubit, WalletState>(
          listener: (_, __) => _refresh(),
        ),
      ],
      child: Scaffold(
        appBar: AppBar(title: const Text('Ví và tài khoản')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showWalletEditor(context),
          icon: const Icon(Icons.add),
          label: const Text('Thêm ví'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('Tổng tài sản hiện tại',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                    const SizedBox(height: 4),
                    Text(formatVND(total),
                        style: theme.textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final w in wallets)
              _WalletTile(wallet: w, balance: _balances[w.key] ?? 0),
          ],
        ),
      ),
    );
  }
}

enum _WalletAction { edit, toggleArchive, delete }

class _WalletTile extends StatelessWidget {
  final WalletInfo wallet;
  final double balance;

  const _WalletTile({required this.wallet, required this.balance});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: wallet.isArchived ? 0.55 : 1,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: wallet.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(wallet.icon, color: wallet.color, size: 22),
          ),
          title: Text(wallet.name),
          subtitle: Text(
            [
              formatVND(balance),
              if (wallet.isArchived) 'Đã đóng',
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: balance < 0
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          onTap: () => showWalletEditor(context, edit: wallet),
          trailing: PopupMenuButton<_WalletAction>(
            tooltip: 'Tùy chọn',
            onSelected: (a) => _onAction(context, a),
            itemBuilder: (_) => [
              const PopupMenuItem(value: _WalletAction.edit, child: Text('Sửa')),
              PopupMenuItem(
                value: _WalletAction.toggleArchive,
                child: Text(wallet.isArchived ? 'Mở lại ví' : 'Đóng ví'),
              ),
              if (!wallet.isDefault)
                PopupMenuItem(
                  value: _WalletAction.delete,
                  child: Text('Xóa',
                      style: TextStyle(color: theme.colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onAction(BuildContext context, _WalletAction action) async {
    final cubit = context.read<WalletCubit>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      switch (action) {
        case _WalletAction.edit:
          await showWalletEditor(context, edit: wallet);
        case _WalletAction.toggleArchive:
          await cubit.setArchived(wallet.key, !wallet.isArchived);
        case _WalletAction.delete:
          final used = await cubit.usageCount(wallet.key);
          if (!context.mounted) return;
          if (used > 0) {
            await showDialog<void>(
              context: context,
              builder: (d) => AlertDialog(
                title: const Text('Không xóa được ví'),
                content: Text(
                  'Ví "${wallet.name}" đã có $used giao dịch. Xóa ví sẽ làm '
                  'sai số dư, nên bạn chỉ có thể đóng ví: ví sẽ ẩn khỏi bộ '
                  'chọn nhưng lịch sử vẫn giữ nguyên.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(d),
                    child: const Text('Đã hiểu'),
                  ),
                ],
              ),
            );
            return;
          }
          final ok = await showDialog<bool>(
            context: context,
            builder: (d) => AlertDialog(
              title: Text('Xóa ví "${wallet.name}"?'),
              content: const Text('Ví chưa có giao dịch nào.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(d, false),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(d, true),
                  child: const Text('Xóa'),
                ),
              ],
            ),
          );
          if (ok == true) await cubit.delete(wallet.key);
      }
    } on StateError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}
