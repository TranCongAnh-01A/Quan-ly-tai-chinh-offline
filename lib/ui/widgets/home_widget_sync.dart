import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../logic/expense/expense_cubit.dart';
import '../../logic/expense/expense_state.dart';
import '../../logic/settings/settings_cubit.dart';
import '../../logic/settings/settings_state.dart';
import '../../services/home_widget_service.dart';

/// Đồng bộ widget màn hình chính mỗi khi giao dịch hoặc cài đặt PIN đổi.
/// Không vẽ gì, chỉ bọc [child].
class HomeWidgetSync extends StatefulWidget {
  final SharedPreferences prefs;
  final Widget child;

  const HomeWidgetSync({super.key, required this.prefs, required this.child});

  @override
  State<HomeWidgetSync> createState() => _HomeWidgetSyncState();
}

class _HomeWidgetSyncState extends State<HomeWidgetSync> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  void _sync() {
    if (!HomeWidgetService.supported || !mounted) return;
    final settings = context.read<SettingsCubit>().state;
    // Chưa đọc xong cài đặt PIN thì chờ — tránh lỡ hiện số tiền khi có PIN
    if (!settings.isLoaded) return;
    HomeWidgetService.sync(
      showAmounts: HomeWidgetService.showAmounts(
        widget.prefs,
        pinEnabled: settings.isPinEnabled,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<ExpenseCubit, ExpenseState>(
          listenWhen: (_, s) => s is ExpenseLoaded,
          listener: (_, __) => _sync(),
        ),
        BlocListener<SettingsCubit, SettingsState>(
          listenWhen: (a, b) =>
              a.isPinEnabled != b.isPinEnabled || a.isLoaded != b.isLoaded,
          listener: (_, __) => _sync(),
        ),
      ],
      child: widget.child,
    );
  }
}

/// Công tắc "Hiện số tiền trên widget" trong Cài đặt (chỉ Android).
class HomeWidgetSettingTile extends StatefulWidget {
  const HomeWidgetSettingTile({super.key});

  @override
  State<HomeWidgetSettingTile> createState() => _HomeWidgetSettingTileState();
}

class _HomeWidgetSettingTileState extends State<HomeWidgetSettingTile> {
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _prefs = p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    if (!HomeWidgetService.supported || prefs == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final pinEnabled = context.watch<SettingsCubit>().state.isPinEnabled;
    final value = HomeWidgetService.showAmounts(prefs, pinEnabled: pinEnabled);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: SwitchListTile(
        secondary: Icon(Icons.widgets_outlined, color: theme.colorScheme.primary),
        title: const Text('Hiện số tiền trên widget'),
        subtitle: Text(
          pinEnabled
              ? 'Widget nằm ngoài khóa PIN, ai cầm máy cũng thấy'
              : 'Widget "Đã chi hôm nay" ở màn hình chính',
        ),
        value: value,
        onChanged: (v) async {
          await prefs.setBool(HomeWidgetService.showAmountsKey, v);
          setState(() {});
          await HomeWidgetService.sync(showAmounts: v);
        },
      ),
    );
  }
}
