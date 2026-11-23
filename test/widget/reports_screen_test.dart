import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mone_jour/core/theme/app_theme.dart';
import 'package:mone_jour/data/models/expense.dart';
import 'package:mone_jour/data/repositories/category_repository.dart';
import 'package:mone_jour/data/repositories/expense_repository.dart';
import 'package:mone_jour/logic/category/category_cubit.dart';
import 'package:mone_jour/logic/expense/expense_cubit.dart';
import 'package:mone_jour/ui/screens/stats/reports_screen.dart';

class MockExpenseRepo extends Mock implements ExpenseRepository {}

class MockCategoryRepo extends Mock implements CategoryRepository {}

Expense tx(int y, int m, int d, double amount,
        {String category = 'food', bool isIncome = false}) =>
    Expense()
      ..amount = amount
      ..category = category
      ..date = DateTime(y, m, d)
      ..isIncome = isIncome
      ..createdAt = DateTime(y, m, d);

/// Dữ liệu 12 tháng có đủ thu, chi nhiều danh mục.
List<Expense> sample() => [
      for (var i = 0; i < 12; i++) ...[
        tx(2026, i + 1 > 11 ? 11 : i + 1, 1, 15000000 + i * 200000,
            isIncome: true, category: 'income'),
        tx(2026, i + 1 > 11 ? 11 : i + 1, 5, 3000000, category: 'bills'),
        tx(2026, i + 1 > 11 ? 11 : i + 1, 9, 1500000 + i * 120000),
        tx(2026, i + 1 > 11 ? 11 : i + 1, 12, 400000 + (i % 3) * 300000,
            category: 'transport'),
      ],
      tx(2025, 12, 20, 2500000, category: 'shopping'),
    ];

void main() {
  /// Đặt MONEJOUR_SHOT=<thư mục> để lưu ảnh chụp màn hình xem bố cục.
  final shotDir = Platform.environment['MONEJOUR_SHOT'];

  Future<Widget> build({required Brightness brightness}) async {
    final expenseRepo = MockExpenseRepo();
    when(() => expenseRepo.watchChanges()).thenAnswer((_) => const Stream.empty());
    final catRepo = MockCategoryRepo();
    when(() => catRepo.watchChanges()).thenAnswer((_) => const Stream.empty());

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => ExpenseCubit(repository: expenseRepo)),
        BlocProvider(create: (_) => CategoryCubit(repository: catRepo)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        // Không dùng AppTheme.light/dark: chúng gọi google_fonts (tải font
        // qua mạng, test không có mạng)
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppTheme.primaryBlue,
            brightness: brightness,
          ),
          fontFamily: 'Roboto',
        ),
        home: ReportsScreen(
          now: DateTime(2026, 11, 23),
          loadExpenses: () async => sample(),
        ),
      ),
    );
  }

  setUpAll(() async {
    if (shotDir == null) return;
    // Nạp font thật để ảnh chụp đọc được chữ (mặc định test dùng font ô vuông)
    const fontDir = 'E:/flutter_windows-stable/flutter/bin/cache/artifacts/material_fonts';
    final roboto = FontLoader('Roboto')
      ..addFont(File('$fontDir/roboto-regular.ttf')
          .readAsBytes()
          .then((b) => ByteData.view(b.buffer)))
      ..addFont(File('$fontDir/roboto-bold.ttf')
          .readAsBytes()
          .then((b) => ByteData.view(b.buffer)));
    await roboto.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(File('$fontDir/materialicons-regular.otf')
          .readAsBytes()
          .then((b) => ByteData.view(b.buffer)));
    await icons.load();
  });

  for (final brightness in Brightness.values) {
    testWidgets('Báo cáo dựng được ở khổ điện thoại (${brightness.name})',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(await build(brightness: brightness));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('So với tháng 10/2026'), findsOneWidget);
      expect(find.text('Xu hướng 12 tháng'), findsOneWidget);
      expect(find.text('Tổng kết năm 2026'), findsOneWidget);

      if (shotDir != null) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('_shots/reports_${brightness.name}.png'),
        );
      }
    });
  }
}
