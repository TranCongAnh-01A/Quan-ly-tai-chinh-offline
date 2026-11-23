import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/categories.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/recurrence.dart';
import '../../../core/utils/reports.dart';
import '../../../data/models/expense.dart';
import '../../../data/repositories/expense_repository.dart';
import '../../../logic/category/category_cubit.dart';
import '../../../logic/expense/expense_cubit.dart';
import '../../../logic/expense/expense_state.dart';

/// Báo cáo: so với tháng trước, xu hướng 12 tháng, xu hướng 1 danh mục,
/// tổng kết năm. Mọi con số tính trong Reports (hàm thuần, có test).
class ReportsScreen extends StatefulWidget {
  /// Nguồn dữ liệu — test truyền danh sách giả, app đọc từ DB.
  final Future<List<Expense>> Function()? loadExpenses;

  /// Thời điểm "hôm nay" (test cố định để kết quả ổn định).
  final DateTime? now;

  const ReportsScreen({super.key, this.loadExpenses, this.now});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  List<Expense>? _all;
  late int _period = Recurrence.periodOf(widget.now ?? DateTime.now());
  String? _trendCategory;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = widget.loadExpenses != null
        ? await widget.loadExpenses!()
        : await ExpenseRepository().getByDateRange(
            DateTime(1970),
            DateTime.now().add(const Duration(days: 36500)),
          );
    if (mounted) setState(() => _all = all);
  }

  @override
  Widget build(BuildContext context) {
    context.watchCategories();
    final all = _all;
    final now = widget.now ?? DateTime.now();
    final current = Recurrence.periodOf(now);

    return BlocListener<ExpenseCubit, ExpenseState>(
      listener: (_, __) => _load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Báo cáo')),
        body: all == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Tháng trước',
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () => setState(
                            () => _period = Recurrence.previousPeriod(_period)),
                      ),
                      Text(Recurrence.label(_period),
                          style: Theme.of(context).textTheme.titleMedium),
                      IconButton(
                        tooltip: 'Tháng sau',
                        icon: const Icon(Icons.chevron_right),
                        onPressed: _period >= current
                            ? null
                            : () => setState(
                                () => _period = Recurrence.nextPeriod(_period)),
                      ),
                    ],
                  ),
                  _ComparisonCard(
                    comparison:
                        Reports.compareWithPreviousMonth(all, _period, now: now),
                  ),
                  const SizedBox(height: 12),
                  _TwelveMonthChart(
                    series: Reports.monthlySeries(all, _period, 12),
                  ),
                  const SizedBox(height: 12),
                  _CategoryTrend(
                    expenses: all,
                    endPeriod: _period,
                    categoryId: _trendCategory,
                    onCategory: (id) => setState(() => _trendCategory = id),
                  ),
                  const SizedBox(height: 12),
                  _YearSummaryCard(
                    summary:
                        Reports.yearSummary(all, Recurrence.yearOf(_period)),
                  ),
                ],
              ),
      ),
    );
  }
}

// ── Thành phần chung ─────────────────────────────────────────────────────

class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const _Section({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          if (subtitle != null)
            Text(subtitle!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// "+17%" / "−5%" / "mới" — chữ dùng màu chữ, mũi tên mang ý nghĩa.
class _Delta extends StatelessWidget {
  final double? percent;

  /// Tăng là xấu (chi tiêu) hay tốt (thu nhập).
  final bool increaseIsBad;

  const _Delta({required this.percent, required this.increaseIsBad});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = percent;
    if (p == null) {
      return Text('mới', style: theme.textTheme.bodySmall);
    }
    final up = p > 0;
    final bad = up == increaseIsBad && p.round() != 0;
    final color = p.round() == 0
        ? theme.colorScheme.onSurfaceVariant
        : (bad ? AppTheme.expenseRed : AppTheme.incomeGreen);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          p.round() == 0
              ? Icons.remove
              : (up ? Icons.arrow_upward : Icons.arrow_downward),
          size: 14,
          color: color,
        ),
        Text('${p.abs().round()}%',
            style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600)),
      ],
    );
  }
}

String _compactVnd(double v) {
  final a = v.abs();
  if (a >= 1e9) return '${(v / 1e9).toStringAsFixed(1)} tỷ';
  if (a >= 1e6) return '${(v / 1e6).toStringAsFixed(a >= 1e7 ? 0 : 1)}tr';
  if (a >= 1e3) return '${(v / 1e3).round()}k';
  return v.round().toString();
}

String _monthShort(int period) => 'T${Recurrence.monthOf(period)}';

// ── So với tháng trước ───────────────────────────────────────────────────

class _ComparisonCard extends StatelessWidget {
  final MonthComparison comparison;

  const _ComparisonCard({required this.comparison});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = comparison;
    final prevLabel = Recurrence.label(c.previous.period).toLowerCase();

    Widget row(String label, double value, double prev, double? percent,
            bool increaseIsBad) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(formatVND(value),
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  Text('trước: ${formatVND(prev)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                ],
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 64,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _Delta(percent: percent, increaseIsBad: increaseIsBad),
                  ),
                ),
              ),
            ],
          ),
        );

    return _Section(
      title: 'So với $prevLabel',
      subtitle: c.uptoDay != null
          ? 'Tháng đang diễn ra: so từ ngày 1 tới ngày ${c.uptoDay} của cả 2 tháng'
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          row('Chi tiêu', c.current.expense, c.previous.expense,
              c.expensePercent, true),
          row('Thu nhập', c.current.income, c.previous.income,
              c.incomePercent, false),
          if (c.biggestChanges.isNotEmpty) ...[
            const Divider(height: 20),
            Text('Thay đổi nhiều nhất', style: theme.textTheme.bodySmall),
            for (final ch in c.biggestChanges)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(getCategoryById(ch.categoryId).icon,
                        size: 18, color: getCategoryById(ch.categoryId).color),
                    const SizedBox(width: 8),
                    Expanded(child: Text(getCategoryById(ch.categoryId).name)),
                    Text(
                      '${ch.delta > 0 ? '+' : '−'}${formatVND(ch.delta.abs())}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 64,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _Delta(percent: ch.percent, increaseIsBad: true),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

// ── Xu hướng 12 tháng ────────────────────────────────────────────────────

class _Legend extends StatelessWidget {
  final List<(Color, String)> items;

  const _Legend(this.items);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 16,
      children: [
        for (final (color, label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 6),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
      ],
    );
  }
}

class _TwelveMonthChart extends StatelessWidget {
  final List<MonthTotals> series;

  const _TwelveMonthChart({required this.series});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxY = series.fold<double>(
        0, (m, t) => math.max(m, math.max(t.income, t.expense)));
    final active = series.where((t) => t.income > 0 || t.expense > 0).toList();
    final avgExpense = active.isEmpty
        ? 0.0
        : active.fold<double>(0, (s, t) => s + t.expense) / active.length;

    return _Section(
      title: 'Xu hướng 12 tháng',
      subtitle: active.isEmpty
          ? 'Chưa có dữ liệu'
          : 'Chi trung bình ${formatVND(avgExpense)}/tháng (${active.length} tháng có dữ liệu)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Legend([
            (AppTheme.incomeGreen, 'Thu nhập'),
            (AppTheme.expenseRed, 'Chi tiêu'),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                maxY: maxY <= 0 ? 1 : maxY * 1.1,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY <= 0 ? 1 : maxY / 4,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: theme.colorScheme.outline.withValues(alpha: 0.4),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      interval: maxY <= 0 ? 1 : maxY / 4,
                      getTitlesWidget: (v, meta) => v == meta.max
                          ? const SizedBox.shrink()
                          : Text(_compactVnd(v),
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= series.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(_monthShort(series[i].period),
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => theme.colorScheme.inverseSurface,
                    getTooltipItem: (group, _, rod, rodIndex) => BarTooltipItem(
                      '${Recurrence.label(series[group.x].period)}\n'
                      '${rodIndex == 0 ? 'Thu' : 'Chi'}: ${formatVND(rod.toY)}',
                      TextStyle(color: theme.colorScheme.onInverseSurface),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < series.length; i++)
                    BarChartGroupData(
                      x: i,
                      // Khe 2px giữa 2 cột của cùng tháng
                      barsSpace: 2,
                      barRods: [
                        _rod(series[i].income, AppTheme.incomeGreen),
                        _rod(series[i].expense, AppTheme.expenseRed),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  BarChartRodData _rod(double value, Color color) => BarChartRodData(
        toY: value,
        color: color,
        width: 7,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      );
}

// ── Xu hướng 1 danh mục ──────────────────────────────────────────────────

class _CategoryTrend extends StatelessWidget {
  final List<Expense> expenses;
  final int endPeriod;
  final String? categoryId;
  final ValueChanged<String> onCategory;

  const _CategoryTrend({
    required this.expenses,
    required this.endPeriod,
    required this.categoryId,
    required this.onCategory,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final months = Reports.monthlySeries(expenses, endPeriod, 6);

    // Danh mục có chi trong 6 tháng, nhiều trước — mặc định chọn cái lớn nhất
    final totals = <String, double>{};
    for (final m in months) {
      m.expenseByCategory.forEach((k, v) => totals[k] = (totals[k] ?? 0) + v);
    }
    final options = totals.keys.toList()
      ..sort((a, b) => totals[b]!.compareTo(totals[a]!));
    if (options.isEmpty) {
      return const _Section(
        title: 'Xu hướng theo danh mục',
        subtitle: 'Chưa có khoản chi nào trong 6 tháng gần đây',
        child: SizedBox.shrink(),
      );
    }
    final selected =
        (categoryId != null && options.contains(categoryId)) ? categoryId! : options.first;
    final category = getCategoryById(selected);
    final values = months.map((m) => m.expenseByCategory[selected] ?? 0).toList();
    final maxY = values.fold<double>(0, math.max);
    final avg = values.fold<double>(0, (s, v) => s + v) / values.length;
    final last = values.last;

    return _Section(
      title: 'Xu hướng theo danh mục',
      subtitle: '6 tháng gần nhất · TB ${formatVND(avg)}/tháng'
          '${avg > 0 && last > avg * 1.2 ? ' · tháng này cao hơn TB' : ''}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButton<String>(
            value: selected,
            isExpanded: true,
            items: [
              for (final id in options)
                DropdownMenuItem(
                  value: id,
                  child: Row(
                    children: [
                      Icon(getCategoryById(id).icon,
                          size: 18, color: getCategoryById(id).color),
                      const SizedBox(width: 8),
                      Text(getCategoryById(id).name),
                    ],
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) onCategory(v);
            },
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 150,
            child: BarChart(
              BarChartData(
                maxY: maxY <= 0 ? 1 : maxY * 1.15,
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: maxY <= 0 ? 1 : maxY / 3,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: theme.colorScheme.outline.withValues(alpha: 0.4),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                extraLinesData: ExtraLinesData(horizontalLines: [
                  HorizontalLine(
                    y: avg,
                    color: theme.colorScheme.onSurfaceVariant,
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ]),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: const AxisTitles(),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= months.length) {
                          return const SizedBox.shrink();
                        }
                        return Text(_monthShort(months[i].period),
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant));
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => theme.colorScheme.inverseSurface,
                    getTooltipItem: (group, _, rod, __) => BarTooltipItem(
                      '${Recurrence.label(months[group.x].period)}\n${formatVND(rod.toY)}',
                      TextStyle(color: theme.colorScheme.onInverseSurface),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < values.length; i++)
                    BarChartGroupData(x: i, barRods: [
                      BarChartRodData(
                        toY: values[i],
                        color: category.color,
                        width: 18,
                        borderRadius:
                            const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ]),
                ],
              ),
            ),
          ),
          Text('Nét đứt: trung bình 6 tháng',
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

// ── Tổng kết năm ─────────────────────────────────────────────────────────

class _YearSummaryCard extends StatelessWidget {
  final YearSummary summary;

  const _YearSummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = summary;
    if (s.activeMonths == 0) {
      return _Section(
        title: 'Tổng kết năm ${s.year}',
        subtitle: 'Chưa có dữ liệu',
        child: const SizedBox.shrink(),
      );
    }
    final top = s.expenseByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final best = s.mostExpensiveMonth;
    final rate = s.savingsRate;

    Widget stat(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 2),
              Text(value,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
        );

    return _Section(
      title: 'Tổng kết năm ${s.year}',
      subtitle: '${s.activeMonths} tháng có dữ liệu',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            stat('Tổng thu', formatVND(s.income)),
            stat('Tổng chi', formatVND(s.expense)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            stat('Để dành được', formatVND(s.net)),
            stat('Tỷ lệ để dành', rate == null ? '—' : '${rate.round()}%'),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            stat('Chi TB/tháng', formatVND(s.avgMonthlyExpense)),
            stat('Tháng chi nhiều nhất',
                best == null ? '—' : '${_monthShort(best.period)} · ${_compactVnd(best.expense)}'),
          ]),
          if (s.largestExpense != null) ...[
            const SizedBox(height: 12),
            Text('Khoản chi lớn nhất',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            Text(
              '${formatVND(s.largestExpense!.amount)} · '
              '${s.largestExpense!.note?.isNotEmpty == true ? s.largestExpense!.note! : getCategoryById(s.largestExpense!.category).name}'
              ' · ${formatDateShort(s.largestExpense!.date)}',
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if (top.isNotEmpty) ...[
            const Divider(height: 24),
            Text('Chi nhiều nhất cho', style: theme.textTheme.bodySmall),
            for (final e in top.take(5))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(getCategoryById(e.key).icon,
                            size: 16, color: getCategoryById(e.key).color),
                        const SizedBox(width: 8),
                        Expanded(child: Text(getCategoryById(e.key).name)),
                        Text('${formatVND(e.value)} · '
                            '${(e.value / s.expense * 100).round()}%'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: s.expense <= 0 ? 0 : e.value / s.expense,
                        minHeight: 6,
                        color: getCategoryById(e.key).color,
                        backgroundColor: theme.colorScheme.outline
                            .withValues(alpha: 0.3),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
