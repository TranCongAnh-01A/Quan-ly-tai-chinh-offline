import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mone_jour/core/constants/wallets.dart';
import 'package:mone_jour/data/models/fixed_expense.dart';
import 'package:mone_jour/data/repositories/fixed_expense_repository.dart';
import 'package:mone_jour/data/repositories/wallet_repository.dart';
import 'package:mone_jour/logic/fixed_expense/fixed_expense_cubit.dart';
import 'package:mone_jour/logic/wallet/wallet_cubit.dart';
import 'package:mone_jour/ui/screens/home/widgets/confirm_payment_sheet.dart';

class MockFixedRepo extends Mock implements FixedExpenseRepository {}

class MockWalletRepo extends Mock implements WalletRepository {}

class FakeFixedExpense extends Fake implements FixedExpense {}

void main() {
  late MockFixedRepo repo;
  late FixedExpenseCubit cubit;
  late WalletCubit walletCubit;

  setUpAll(() => registerFallbackValue(FakeFixedExpense()));

  setUp(() {
    repo = MockFixedRepo();
    when(() => repo.watchChanges()).thenAnswer((_) => const Stream.empty());
    when(() => repo.getAll()).thenAnswer((_) async => []);
    when(() => repo.executeFixedExpense(
          any(),
          walletKey: any(named: 'walletKey'),
          period: any(named: 'period'),
          amount: any(named: 'amount'),
          date: any(named: 'date'),
        )).thenAnswer((_) async {});
    when(() => repo.skipPeriod(any(), any())).thenAnswer((_) async {});
    cubit = FixedExpenseCubit(
      repository: repo,
      rescheduleReminders: (_) async {},
    );

    final walletRepo = MockWalletRepo();
    when(() => walletRepo.watchChanges()).thenAnswer((_) => const Stream.empty());
    walletCubit = WalletCubit(repository: walletRepo);
  });

  tearDown(() async {
    await cubit.close();
    await walletCubit.close();
    WalletRegistry.reset();
  });

  FixedExpense rent() => FixedExpense()
    ..id = 7
    ..title = 'Tiền điện'
    ..amount = 500000
    ..categoryId = 'bills'
    ..createdAt = DateTime(2026, 1, 1)
    ..dueDay = 5
    ..walletKey = 'bank'
    ..lastHandledPeriod = 202610;

  Widget wrap(Widget child) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: cubit),
          BlocProvider.value(value: walletCubit),
        ],
        child: MaterialApp(home: Scaffold(body: child)),
      );

  testWidgets('Mở sheet chưa trừ tiền; bấm xác nhận mới ghi với số tiền đã sửa',
      (tester) async {
    await tester.pumpWidget(wrap(ConfirmPaymentSheet(template: rent())));

    verifyNever(() => repo.executeFixedExpense(any(),
        walletKey: any(named: 'walletKey'),
        period: any(named: 'period'),
        amount: any(named: 'amount'),
        date: any(named: 'date')));
    expect(find.textContaining('Tháng 11/2026'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '620000');
    await tester.tap(find.text('Xác nhận đã trả'));
    await tester.pumpAndSettle();

    verify(() => repo.executeFixedExpense(
          any(),
          walletKey: 'bank', // ví mặc định của khoản
          period: 202611,
          amount: 620000,
          date: any(named: 'date'),
        )).called(1);
  });

  testWidgets('Bỏ qua kỳ: không tạo giao dịch', (tester) async {
    await tester.pumpWidget(wrap(ConfirmPaymentSheet(template: rent())));

    await tester.tap(find.textContaining('Bỏ qua tháng 11/2026'));
    await tester.pumpAndSettle();

    verify(() => repo.skipPeriod(any(), 202611)).called(1);
    verifyNever(() => repo.executeFixedExpense(any(),
        walletKey: any(named: 'walletKey'),
        period: any(named: 'period'),
        amount: any(named: 'amount'),
        date: any(named: 'date')));
  });
}
