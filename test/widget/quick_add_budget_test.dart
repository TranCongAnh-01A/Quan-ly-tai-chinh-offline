import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mone_jour/data/models/budget.dart';
import 'package:mone_jour/data/models/expense.dart';
import 'package:mone_jour/data/repositories/budget_repository.dart';
import 'package:mone_jour/data/repositories/expense_repository.dart';
import 'package:mone_jour/logic/budget/budget_cubit.dart';
import 'package:mone_jour/logic/expense/expense_cubit.dart';
import 'package:mone_jour/ui/screens/home/widgets/quick_add_bar.dart';

class MockExpenseRepo extends Mock implements ExpenseRepository {}

class MockBudgetRepo extends Mock implements BudgetRepository {}

class FakeExpense extends Fake implements Expense {}

void main() {
  late MockExpenseRepo expenseRepo;
  late MockBudgetRepo budgetRepo;
  late ExpenseCubit expenseCubit;
  late BudgetCubit budgetCubit;

  setUpAll(() => registerFallbackValue(FakeExpense()));

  setUp(() {
    expenseRepo = MockExpenseRepo();
    budgetRepo = MockBudgetRepo();
    when(() => expenseRepo.watchChanges()).thenAnswer((_) => const Stream.empty());
    when(() => budgetRepo.watchChanges()).thenAnswer((_) => const Stream.empty());
    when(() => expenseRepo.add(any())).thenAnswer((_) async => 1);
    // Ăn uống: hạn mức 500k, đã chi 450k
    when(() => budgetRepo.getByCategoryMonth('food', any(), any()))
        .thenAnswer((_) async => Budget()
          ..id = 1
          ..categoryId = 'food'
          ..amountLimit = 500000
          ..month = 11
          ..year = 2026);
    when(() => budgetRepo.getByCategoryMonth(
            any(that: isNot('food')), any(), any()))
        .thenAnswer((_) async => null);
    when(() => expenseRepo.getCategorySpending('food', any(), any()))
        .thenAnswer((_) async => 450000);

    expenseCubit = ExpenseCubit(repository: expenseRepo);
    budgetCubit = BudgetCubit(
      budgetRepository: budgetRepo,
      expenseRepository: expenseRepo,
    );
  });

  tearDown(() async {
    await expenseCubit.close();
    await budgetCubit.close();
  });

  Widget wrap() => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: expenseCubit),
          BlocProvider.value(value: budgetCubit),
        ],
        child: const MaterialApp(home: Scaffold(body: QuickAddBar())),
      );

  Future<void> submit(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  testWidgets('Vượt hạn mức: cảnh báo, bấm Hủy thì không lưu và giữ chữ',
      (tester) async {
    await tester.pumpWidget(wrap());
    await submit(tester, 'cafe 100k');

    expect(find.text('Vượt hạn mức!'), findsOneWidget);
    await tester.tap(find.text('Hủy'));
    await tester.pumpAndSettle();

    verifyNever(() => expenseRepo.add(any()));
    expect(find.text('cafe 100k'), findsOneWidget);
  });

  testWidgets('Vượt hạn mức: bấm "Vẫn lưu" thì lưu', (tester) async {
    await tester.pumpWidget(wrap());
    await submit(tester, 'cafe 100k');

    await tester.tap(find.text('Vẫn lưu'));
    await tester.pumpAndSettle();

    verify(() => expenseRepo.add(any())).called(1);
  });

  testWidgets('Danh mục không có hạn mức: lưu luôn, không hỏi', (tester) async {
    await tester.pumpWidget(wrap());
    await submit(tester, 'grab 52k');

    expect(find.byType(AlertDialog), findsNothing);
    verify(() => expenseRepo.add(any())).called(1);
  });

  testWidgets('Khoản thu không kiểm tra hạn mức', (tester) async {
    await tester.pumpWidget(wrap());
    await submit(tester, 'lương 15tr');

    expect(find.byType(AlertDialog), findsNothing);
    verifyNever(() => budgetRepo.getByCategoryMonth(any(), any(), any()));
    verify(() => expenseRepo.add(any())).called(1);
  });
}
