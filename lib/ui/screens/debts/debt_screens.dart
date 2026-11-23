import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../data/models/expense.dart';
import '../../../data/repositories/debt_repository.dart';
import '../../../logic/debt/debt_cubit.dart';
import '../../widgets/wallet_picker.dart';
import 'debt_sheets.dart';

/// Danh sách vay/nợ: 2 tab "Người khác nợ tôi" và "Tôi nợ".
class DebtListScreen extends StatelessWidget {
  const DebtListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<DebtCubit>().state;
    return DefaultTabController(
      length: 2,
      child: Builder(builder: (context) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Vay / nợ'),
            bottom: TabBar(tabs: [
              Tab(text: 'Họ nợ tôi · ${formatVND(state.totalOwedToMe)}'),
              Tab(text: 'Tôi nợ · ${formatVND(state.totalIOwe)}'),
            ]),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showDebtEditor(
              context,
              isLending: DefaultTabController.of(context).index == 0,
            ),
            icon: const Icon(Icons.add),
            label: const Text('Thêm khoản'),
          ),
          body: TabBarView(children: [
            _DebtList(items: state.ofKind(lending: true), lending: true),
            _DebtList(items: state.ofKind(lending: false), lending: false),
          ]),
        );
      }),
    );
  }
}

class _DebtList extends StatelessWidget {
  final List<DebtSummary> items;
  final bool lending;

  const _DebtList({required this.items, required this.lending});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            lending
                ? 'Chưa có ai nợ bạn.\nGhi lại khi cho ai đó vay để khỏi quên.'
                : 'Bạn không nợ ai.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: items.length,
      itemBuilder: (_, i) => DebtTile(summary: items[i]),
    );
  }
}

class DebtTile extends StatelessWidget {
  final DebtSummary summary;

  const DebtTile({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = summary.debt;
    final overdue = summary.isOverdue(DateTime.now());
    final progress = d.amount <= 0 ? 1.0 : (summary.repaid / d.amount).clamp(0.0, 1.0);
    final color = d.isLending ? AppTheme.incomeGreen : AppTheme.expenseRed;

    return Opacity(
      opacity: summary.isSettled ? 0.6 : 1,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => DebtDetailScreen(debtId: d.id),
          )),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.15),
                      child: Text(
                        d.personName.isEmpty ? '?' : d.personName[0].toUpperCase(),
                        style: TextStyle(color: color, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.personName,
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600)),
                          Text(
                            summary.isSettled
                                ? 'Đã trả xong'
                                : (d.dueDate == null
                                    ? 'Không có hạn'
                                    : '${overdue ? 'Quá hạn' : 'Hạn'} ${formatDateShort(d.dueDate!)}'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: overdue
                                  ? AppTheme.expenseRed
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(formatVND(summary.remaining),
                            style: theme.textTheme.titleMedium?.copyWith(
                                color: color, fontWeight: FontWeight.bold)),
                        Text('/ ${formatVND(d.amount)}',
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DebtDetailScreen extends StatelessWidget {
  final int debtId;

  const DebtDetailScreen({super.key, required this.debtId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = context.watch<DebtCubit>().state.byId(debtId);
    if (summary == null) {
      // Vừa bị xóa
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final d = summary.debt;
    final color = d.isLending ? AppTheme.incomeGreen : AppTheme.expenseRed;

    return Scaffold(
      appBar: AppBar(
        title: Text(d.personName),
        actions: [
          IconButton(
            tooltip: 'Sửa',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showDebtEditor(context, edit: d),
          ),
          IconButton(
            tooltip: 'Xóa',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context, summary),
          ),
        ],
      ),
      floatingActionButton: summary.isSettled
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showRepaymentSheet(context, summary),
              icon: const Icon(Icons.payments_outlined),
              label: Text(d.isLending ? 'Ghi nhận được trả' : 'Ghi nhận đã trả'),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    d.isLending
                        ? '${d.personName} còn nợ bạn'
                        : 'Bạn còn nợ ${d.personName}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(formatVND(summary.remaining),
                      style: theme.textTheme.headlineSmall?.copyWith(
                          color: color, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                    'Gốc ${formatVND(d.amount)} · đã trả ${formatVND(summary.repaid)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    'Ngày vay ${formatDateShort(d.date)}'
                    '${d.dueDate != null ? ' · hạn ${formatDateShort(d.dueDate!)}' : ''}',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (d.note != null && d.note!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(d.note!, textAlign: TextAlign.center),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Dòng tiền', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          if (summary.entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Chưa ghi dòng tiền nào vào ví cho khoản này.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          for (final e in summary.entries) _EntryTile(expense: e, debt: summary),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, DebtSummary summary) async {
    final cubit = context.read<DebtCubit>();
    final navigator = Navigator.of(context);
    final hasEntries = summary.entries.isNotEmpty;
    final choice = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Xóa khoản với ${summary.debt.personName}?'),
        content: Text(hasEntries
            ? 'Khoản này có ${summary.entries.length} dòng tiền trong ví.\n\n'
                '"Xóa cả dòng tiền": số dư ví quay về như chưa từng vay.\n'
                '"Chỉ xóa khoản": giữ dòng tiền trong lịch sử ví.'
            : 'Không thể hoàn tác.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Hủy'),
          ),
          if (hasEntries)
            TextButton(
              onPressed: () => Navigator.pop(d, 'keep'),
              child: const Text('Chỉ xóa khoản'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(d, 'all'),
            child: Text(hasEntries ? 'Xóa cả dòng tiền' : 'Xóa'),
          ),
        ],
      ),
    );
    if (choice == null) return;
    await cubit.delete(summary.debt.id, deleteEntries: choice == 'all');
    navigator.pop();
  }
}

class _EntryTile extends StatelessWidget {
  final Expense expense;
  final DebtSummary debt;

  const _EntryTile({required this.expense, required this.debt});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final repayment = DebtSummary.isRepayment(debt.debt, expense);
    final moneyIn = expense.isIncome;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        repayment ? Icons.check_circle_outline : Icons.handshake_outlined,
        color: theme.colorScheme.primary,
      ),
      title: Text(expense.note ?? (repayment ? 'Trả nợ' : 'Khoản vay')),
      subtitle: Row(
        children: [
          Text('${formatDateShort(expense.date)} · '),
          Flexible(child: WalletLabel(walletKey: expense.effectiveWalletKey)),
        ],
      ),
      trailing: Text(
        '${moneyIn ? '+' : '−'}${formatVND(expense.amount)}',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: moneyIn ? AppTheme.incomeGreen : AppTheme.expenseRed,
        ),
      ),
    );
  }
}
