import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mone_jour/core/constants/categories.dart';
import 'package:mone_jour/data/repositories/category_repository.dart';
import 'package:mone_jour/logic/category/category_cubit.dart';
import 'package:mone_jour/services/import_service.dart';

class MockCategoryRepository extends Mock implements CategoryRepository {}

ExpenseCategory cat(
  String id, {
  String? name,
  bool isIncome = false,
  bool isHidden = false,
  bool isDefault = false,
}) =>
    ExpenseCategory(
      id: id,
      name: name ?? id,
      icon: Icons.more_horiz,
      color: const Color(0xFF94A3B8),
      isIncome: isIncome,
      isHidden: isHidden,
      isDefault: isDefault,
    );

void main() {
  tearDown(CategoryRegistry.reset);

  group('CategoryRegistry / getCategoryById', () {
    test('Mặc định trả về danh mục có sẵn khi chưa nạp DB', () {
      expect(getCategoryById('food').name, 'Ăn uống');
    });

    test('Mã lạ (VD transfer, danh mục đã xóa) rơi về "Khác"', () {
      expect(getCategoryById('transfer').id, fallbackExpenseCategoryId);
      expect(getCategoryById('c_123').id, fallbackExpenseCategoryId);
    });

    test('Danh mục tự tạo tra được sau khi nạp registry', () {
      CategoryRegistry.replaceAll([
        ...defaultExpenseCategories,
        cat('c_1', name: 'Cà phê'),
      ]);
      expect(getCategoryById('c_1').name, 'Cà phê');
    });

    test('Đổi tên danh mục mặc định được phản ánh khi tra cứu', () {
      CategoryRegistry.replaceAll([
        cat('food', name: 'Ăn ngoài', isDefault: true),
        cat('other', name: 'Khác', isDefault: true),
      ]);
      expect(getCategoryById('food').name, 'Ăn ngoài');
    });
  });

  group('selectableCategories', () {
    setUp(() {
      CategoryRegistry.replaceAll([
        cat('food'),
        cat('c_hidden', isHidden: true),
        cat('other'),
        cat('income', isIncome: true),
        cat('c_salary', isIncome: true),
      ]);
    });

    test('Chỉ lấy đúng loại thu/chi và bỏ danh mục đang ẩn', () {
      expect(
        selectableCategories(isIncome: false).map((c) => c.id),
        ['food', 'other'],
      );
      expect(
        selectableCategories(isIncome: true).map((c) => c.id),
        ['income', 'c_salary'],
      );
    });

    test('Giữ danh mục ẩn nếu đang được chọn (sửa giao dịch cũ)', () {
      expect(
        selectableCategories(isIncome: false, keepId: 'c_hidden')
            .map((c) => c.id),
        contains('c_hidden'),
      );
    });
  });

  group('CategoryCubit', () {
    late MockCategoryRepository repo;
    late CategoryCubit cubit;

    final stored = [
      cat('food', name: 'Ăn uống'),
      cat('transport', name: 'Di chuyển'),
      cat('other', name: 'Khác'),
      cat('income', name: 'Thu nhập', isIncome: true),
      cat('c_bonus', name: 'Thưởng', isIncome: true),
    ];

    setUp(() async {
      repo = MockCategoryRepository();
      when(() => repo.watchChanges()).thenAnswer((_) => const Stream.empty());
      when(() => repo.getAll()).thenAnswer((_) async => stored);
      cubit = CategoryCubit(repository: repo);
      await cubit.load();
    });

    tearDown(() => cubit.close());

    test('load() cập nhật registry và tăng revision', () async {
      final before = cubit.state.revision;
      await cubit.load();
      expect(cubit.state.revision, before + 1);
      expect(getCategoryById('c_bonus').name, 'Thưởng');
    });

    test('isNameTaken không phân biệt hoa thường, chỉ trong cùng loại', () {
      expect(cubit.isNameTaken('  ăn UỐNG ', isIncome: false), isTrue);
      expect(cubit.isNameTaken('Ăn uống', isIncome: true), isFalse);
      expect(
        cubit.isNameTaken('Ăn uống', isIncome: false, exceptId: 'food'),
        isFalse,
      );
    });

    test('add() cắt khoảng trắng ở tên và trả về mã mới', () async {
      when(() => repo.add(
            name: any(named: 'name'),
            iconKey: any(named: 'iconKey'),
            colorValue: any(named: 'colorValue'),
            isIncome: any(named: 'isIncome'),
          )).thenAnswer((_) async => 'c_new');

      final id = await cubit.add(
        name: '  Cà phê ',
        iconKey: 'coffee',
        colorValue: 0xFF000000,
        isIncome: false,
      );

      expect(id, 'c_new');
      verify(() => repo.add(
            name: 'Cà phê',
            iconKey: 'coffee',
            colorValue: 0xFF000000,
            isIncome: false,
          )).called(1);
    });

    test('Sắp xếp trong nhóm chi giữ nguyên nhóm thu ở sau', () async {
      when(() => repo.reorder(any())).thenAnswer((_) async {});

      await cubit.reorderWithinType(isIncome: false, oldIndex: 2, newIndex: 0);

      verify(() => repo.reorder(
            ['other', 'food', 'transport', 'income', 'c_bonus'],
          )).called(1);
    });

    test('Sắp xếp trong nhóm thu không xáo trộn nhóm chi', () async {
      when(() => repo.reorder(any())).thenAnswer((_) async {});

      await cubit.reorderWithinType(isIncome: true, oldIndex: 1, newIndex: 0);

      verify(() => repo.reorder(
            ['food', 'transport', 'other', 'c_bonus', 'income'],
          )).called(1);
    });
  });

  group('ImportService đọc danh mục từ backup', () {
    final service = ImportService();

    test('categoryFromJson đọc đủ trường', () {
      final c = service.categoryFromJson({
        'key': 'c_1',
        'name': 'Cà phê',
        'iconKey': 'coffee',
        'colorValue': 0xFFFF6B6B,
        'isIncome': false,
        'sortOrder': 4,
        'isDefault': false,
        'isHidden': true,
      })!;

      expect(c.key, 'c_1');
      expect(c.name, 'Cà phê');
      expect(c.iconKey, 'coffee');
      expect(c.colorValue, 0xFFFF6B6B);
      expect(c.sortOrder, 4);
      expect(c.isHidden, isTrue);
    });

    test('categoryFromJson bỏ qua bản ghi thiếu key hoặc tên', () {
      expect(service.categoryFromJson({'name': 'X'}), isNull);
      expect(service.categoryFromJson({'key': 'c_1', 'name': ''}), isNull);
    });

    test('categoryFromCsvRow chấp nhận dòng thiếu cột tùy chọn', () {
      final c = service.categoryFromCsvRow(['c_2', 'Thú cưng'])!;
      expect(c.iconKey, 'other');
      expect(c.isIncome, isFalse);
    });

    test('categoryFromCsvRow đọc bool dạng chuỗi', () {
      final c = service.categoryFromCsvRow(
        ['c_3', 'Lãi', 'invest', '4278255360', 'true', '2', 'false', 'false'],
      )!;
      expect(c.isIncome, isTrue);
      expect(c.colorValue, 4278255360);
    });
  });
}
