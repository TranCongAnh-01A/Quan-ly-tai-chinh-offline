import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mone_jour/core/constants/categories.dart';
import 'package:mone_jour/data/repositories/category_repository.dart';
import 'package:mone_jour/logic/category/category_cubit.dart';
import 'package:mone_jour/ui/screens/categories/category_management_screen.dart';
import 'package:mone_jour/ui/widgets/category_picker.dart';

class MockCategoryRepository extends Mock implements CategoryRepository {}

void main() {
  late MockCategoryRepository repo;
  late CategoryCubit cubit;

  setUp(() async {
    repo = MockCategoryRepository();
    when(() => repo.watchChanges()).thenAnswer((_) => const Stream.empty());
    when(() => repo.getAll()).thenAnswer((_) async => defaultExpenseCategories);
    cubit = CategoryCubit(repository: repo);
    await cubit.load();
  });

  tearDown(() async {
    await cubit.close();
    CategoryRegistry.reset();
  });

  Widget wrap(Widget child) => BlocProvider.value(
        value: cubit,
        child: MaterialApp(home: child),
      );

  testWidgets('Tab chi tiêu liệt kê danh mục chi, tab thu liệt kê danh mục thu',
      (tester) async {
    await tester.pumpWidget(wrap(const CategoryManagementScreen()));

    expect(find.text('Ăn uống'), findsOneWidget);
    expect(find.text('Thu nhập'), findsOneWidget); // nhãn tab

    await tester.tap(find.widgetWithText(Tab, 'Thu nhập'));
    await tester.pumpAndSettle();

    expect(find.text('Ăn uống'), findsNothing);
    expect(find.text('Thu nhập'), findsNWidgets(2)); // tab + danh mục
  });

  testWidgets('Tạo danh mục trùng tên thì báo lỗi, không gọi lưu',
      (tester) async {
    await tester.pumpWidget(wrap(const CategoryManagementScreen()));

    await tester.tap(find.text('Thêm danh mục'));
    await tester.pumpAndSettle();
    expect(find.text('Danh mục chi mới'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ăn uống');
    await tester.tap(find.text('Tạo danh mục'));
    await tester.pumpAndSettle();

    expect(find.text('Đã có danh mục tên này'), findsOneWidget);
    verifyNever(() => repo.add(
          name: any(named: 'name'),
          iconKey: any(named: 'iconKey'),
          colorValue: any(named: 'colorValue'),
          isIncome: any(named: 'isIncome'),
        ));
  });

  testWidgets('Tạo danh mục từ bộ chọn thì chọn luôn danh mục mới',
      (tester) async {
    when(() => repo.add(
          name: any(named: 'name'),
          iconKey: any(named: 'iconKey'),
          colorValue: any(named: 'colorValue'),
          isIncome: any(named: 'isIncome'),
        )).thenAnswer((_) async => 'c_new');

    String? selected;
    await tester.pumpWidget(wrap(Scaffold(
      body: CategoryPicker(
        selectedCategoryId: 'food',
        onSelected: (id) => selected = id,
      ),
    )));

    // Bộ chọn chi không hiện danh mục thu
    expect(find.text('Thu nhập'), findsNothing);

    await tester.tap(find.text('Thêm'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cà phê');
    await tester.tap(find.text('Tạo danh mục'));
    await tester.pumpAndSettle();

    expect(selected, 'c_new');
  });
}
