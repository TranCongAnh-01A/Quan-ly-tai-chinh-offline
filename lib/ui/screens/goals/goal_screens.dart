import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/categories.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/currency_input_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../data/models/savings_goal.dart';
import '../../../logic/savings_goal/savings_goal_cubit.dart';
import '../../widgets/form_fields.dart';

/// Danh sách mục tiêu tiết kiệm.
class GoalListScreen extends StatelessWidget {
  const GoalListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<SavingsGoalCubit>().state;

    return Scaffold(
      appBar: AppBar(title: const Text('Mục tiêu tiết kiệm')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showGoalEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('Mục tiêu mới'),
      ),
      body: state.goals.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Đặt mục tiêu như "Mua laptop" hay "Quỹ khẩn cấp" rồi góp '
                  'dần mỗi tháng.\n\nGóp vào mục tiêu chỉ là để dành: tiền '
                  'vẫn nằm trong ví, không bị trừ.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                for (final g in state.goals) GoalCard(goal: g),
              ],
            ),
    );
  }
}

class GoalCard extends StatelessWidget {
  final SavingsGoal goal;

  const GoalCard({super.key, required this.goal});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = Color(goal.colorValue);
    final monthly = goal.monthlyNeeded(DateTime.now());

    return Opacity(
      opacity: goal.isClosed ? 0.55 : 1,
      child: Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => GoalDetailScreen(goalId: goal.id),
          )),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(iconForKey(goal.iconKey), color: color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(goal.name,
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600)),
                          Text(
                            goal.isReached
                                ? 'Đã đạt mục tiêu 🎉'
                                : (monthly != null
                                    ? 'Cần ~${formatVND(monthly)}/tháng'
                                    : (goal.deadline != null
                                        ? 'Đã quá hạn ${formatDateShort(goal.deadline!)}'
                                        : 'Còn ${formatVND(goal.remainingAmount)}')),
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Text('${(goal.progress * 100).round()}%',
                        style: theme.textTheme.titleMedium?.copyWith(
                            color: color, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: goal.progress,
                    minHeight: 8,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.15),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${formatVND(goal.savedAmount)} / ${formatVND(goal.targetAmount)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GoalDetailScreen extends StatelessWidget {
  final int goalId;

  const GoalDetailScreen({super.key, required this.goalId});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = context.watch<SavingsGoalCubit>().state.byId(goalId);
    if (goal == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final cubit = context.read<SavingsGoalCubit>();
    // Mới nhất trước, nhưng giữ chỉ số gốc để xóa đúng phần tử
    final entries = goal.entries.asMap().entries.toList().reversed.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(goal.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              switch (v) {
                case 'edit':
                  await showGoalEditor(context, edit: goal);
                case 'close':
                  await cubit.setClosed(goal, !goal.isClosed);
                case 'delete':
                  final navigator = Navigator.of(context);
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (d) => AlertDialog(
                      title: Text('Xóa mục tiêu "${goal.name}"?'),
                      content: const Text(
                          'Lịch sử góp sẽ mất. Số dư ví không đổi vì góp '
                          'mục tiêu chưa bao giờ trừ tiền ví.'),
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
                  if (ok == true) {
                    await cubit.delete(goal.id);
                    navigator.pop();
                  }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Sửa')),
              PopupMenuItem(
                value: 'close',
                child: Text(goal.isClosed ? 'Mở lại' : 'Đóng mục tiêu'),
              ),
              const PopupMenuItem(value: 'delete', child: Text('Xóa')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GoalCard(goal: goal),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _showEntrySheet(context, goal, withdraw: false),
                  icon: const Icon(Icons.add),
                  label: const Text('Góp thêm'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: goal.savedAmount <= 0
                      ? null
                      : () => _showEntrySheet(context, goal, withdraw: true),
                  icon: const Icon(Icons.remove),
                  label: const Text('Rút bớt'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Góp chỉ đánh dấu tiền để dành, không trừ số dư ví.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Text('Lịch sử', style: theme.textTheme.titleSmall),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text('Chưa góp lần nào.', style: theme.textTheme.bodySmall),
            ),
          for (final item in entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.value.note?.isNotEmpty == true
                  ? item.value.note!
                  : (item.value.amount >= 0 ? 'Góp thêm' : 'Rút bớt')),
              subtitle: Text(item.value.date == null
                  ? ''
                  : formatDateShort(item.value.date!)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${item.value.amount >= 0 ? '+' : '−'}${formatVND(item.value.amount.abs())}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: item.value.amount >= 0
                          ? AppTheme.incomeGreen
                          : AppTheme.expenseRed,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Xóa lần này',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => cubit.removeEntry(goal.id, item.key),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showEntrySheet(
    BuildContext context,
    SavingsGoal goal, {
    required bool withdraw,
  }) {
    return showAppSheet<void>(
      context,
      (_) => BlocProvider.value(
        value: context.read<SavingsGoalCubit>(),
        child: _GoalEntrySheet(goal: goal, withdraw: withdraw),
      ),
    );
  }
}

class _GoalEntrySheet extends StatefulWidget {
  final SavingsGoal goal;
  final bool withdraw;

  const _GoalEntrySheet({required this.goal, required this.withdraw});

  @override
  State<_GoalEntrySheet> createState() => _GoalEntrySheetState();
}

class _GoalEntrySheetState extends State<_GoalEntrySheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final suggested = widget.withdraw
        ? 0.0
        : (widget.goal.monthlyNeeded(DateTime.now()) ?? 0);
    _amount.text = formatVndInput(suggested.roundToDouble());
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseVndInput(_amount.text);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Nhập số tiền');
      return;
    }
    if (widget.withdraw && amount > widget.goal.savedAmount + 0.5) {
      setState(() =>
          _error = 'Chỉ còn ${formatVND(widget.goal.savedAmount)} để rút');
      return;
    }
    await context.read<SavingsGoalCubit>().contribute(
          widget.goal.id,
          widget.withdraw ? -amount : amount,
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return FormSheetScaffold(
      title: widget.withdraw
          ? 'Rút bớt từ "${widget.goal.name}"'
          : 'Góp vào "${widget.goal.name}"',
      submitLabel: widget.withdraw ? 'Rút' : 'Góp',
      onSubmit: _save,
      children: [
        AmountField(
          controller: _amount,
          autofocus: true,
          errorText: _error,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _note,
          decoration: InputDecoration(
            labelText: 'Ghi chú',
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }
}

/// Tạo / sửa mục tiêu.
Future<void> showGoalEditor(BuildContext context, {SavingsGoal? edit}) {
  return showAppSheet<void>(
    context,
    (_) => BlocProvider.value(
      value: context.read<SavingsGoalCubit>(),
      child: _GoalEditor(edit: edit),
    ),
  );
}

class _GoalEditor extends StatefulWidget {
  final SavingsGoal? edit;

  const _GoalEditor({this.edit});

  @override
  State<_GoalEditor> createState() => _GoalEditorState();
}

class _GoalEditorState extends State<_GoalEditor> {
  final _name = TextEditingController();
  final _target = TextEditingController();
  String _iconKey = 'savings';
  Color _color = categoryColorOptions[4];
  DateTime? _deadline;
  String? _nameError;
  String? _targetError;

  @override
  void initState() {
    super.initState();
    final g = widget.edit;
    if (g != null) {
      _name.text = g.name;
      _target.text = formatVndInput(g.targetAmount);
      _iconKey = g.iconKey;
      _color = Color(g.colorValue);
      _deadline = g.deadline;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final target = parseVndInput(_target.text);
    setState(() {
      _nameError = name.isEmpty ? 'Nhập tên mục tiêu' : null;
      _targetError = (target == null || target <= 0) ? 'Nhập số tiền cần đạt' : null;
    });
    if (_nameError != null || _targetError != null) return;

    final goal = (widget.edit ?? (SavingsGoal()..createdAt = DateTime.now()))
      ..name = name
      ..targetAmount = target!
      ..iconKey = _iconKey
      ..colorValue = _color.toARGB32()
      ..deadline = _deadline;
    await context.read<SavingsGoalCubit>().save(goal);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const icons = [
      'savings', 'travel', 'home', 'motorbike', 'phone', 'education',
      'gift', 'family', 'health', 'invest', 'shopping', 'other',
    ];
    return FormSheetScaffold(
      title: widget.edit == null ? 'Mục tiêu mới' : 'Sửa mục tiêu',
      submitLabel: widget.edit == null ? 'Tạo mục tiêu' : 'Lưu',
      onSubmit: _save,
      children: [
        TextField(
          controller: _name,
          autofocus: widget.edit == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Tên (VD: Mua laptop, Quỹ khẩn cấp)',
            errorText: _nameError,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 12),
        AmountField(
          controller: _target,
          label: 'Số tiền cần đạt',
          errorText: _targetError,
        ),
        const SizedBox(height: 12),
        DateField(
          label: 'Hạn hoàn thành (tùy chọn)',
          value: _deadline,
          firstDate: DateTime.now(),
          onChanged: (d) => setState(() => _deadline = d),
          onClear: () => setState(() => _deadline = null),
        ),
        const SizedBox(height: 16),
        Text('Biểu tượng & màu', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final key in icons)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _iconKey = key),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: key == _iconKey
                        ? _color.withValues(alpha: 0.18)
                        : theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: key == _iconKey ? _color : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Icon(iconForKey(key),
                      color: key == _iconKey
                          ? _color
                          : theme.colorScheme.onSurfaceVariant),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in categoryColorOptions)
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _color = c),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c.toARGB32() == _color.toARGB32()
                          ? theme.colorScheme.onSurface
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
