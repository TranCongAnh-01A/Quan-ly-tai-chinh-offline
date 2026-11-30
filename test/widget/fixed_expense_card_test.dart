import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mone_jour/data/models/fixed_expense.dart';
import 'package:mone_jour/data/repositories/category_repository.dart';
import 'package:mone_jour/logic/category/category_cubit.dart';
import 'package:mone_jour/ui/widgets/fixed_expense_card.dart';

class MockCategoryRepo extends Mock implements CategoryRepository {}

FixedExpense _template({required int lastHandledPeriod}) => FixedExpense()
  ..title = 'Tiền trọ phòng tầng 3'
  ..amount = 2500000
  ..categoryId = 'bills'
  ..createdAt = DateTime(2026, 1, 1)
  ..dueDay = 5
  ..lastHandledPeriod = lastHandledPeriod;

/// Trên Trang chủ, 3 thẻ chia nhau 1 hàng cao 140 — màn 360dp thì mỗi thẻ
/// chỉ rộng ~100dp. Trước đây nhãn hạn nằm cạnh icon nên bị tràn ngang.
Future<void> _pumpCard(WidgetTester tester, FixedExpense template) async {
  final catRepo = MockCategoryRepo();
  when(() => catRepo.watchChanges()).thenAnswer((_) => const Stream.empty());

  await tester.pumpWidget(
    BlocProvider(
      create: (_) => CategoryCubit(repository: catRepo),
      child: MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 100,
              height: 140,
              child: FixedExpenseCard(template: template, onTap: () {}),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('thẻ hẹp đang chờ xác nhận không bị tràn', (tester) async {
    // Kỳ đã xử lý từ lâu → kỳ kế tiếp đã quá hạn → "Chờ xác nhận"
    await _pumpCard(tester, _template(lastHandledPeriod: 200001));

    expect(tester.takeException(), isNull);
    expect(find.text('Chờ xác nhận'), findsOneWidget);
  });

  testWidgets('thẻ hẹp chưa tới hạn hiện ngày, không bị tràn', (tester) async {
    // Kỳ đã xử lý ở tương lai xa → chưa có kỳ nào tới hạn
    await _pumpCard(tester, _template(lastHandledPeriod: 999901));

    expect(tester.takeException(), isNull);
    expect(find.text('Ngày 5'), findsOneWidget);
  });
}
