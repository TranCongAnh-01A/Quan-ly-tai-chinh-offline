import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/categories.dart';
import '../../data/repositories/category_repository.dart';

extension WatchCategories on BuildContext {
  /// Gọi đầu `build()` của widget có hiển thị danh mục qua getCategoryById():
  /// đăng ký vẽ lại khi người dùng đổi tên/icon/màu danh mục.
  void watchCategories() => watch<CategoryCubit>();
}

class CategoryState extends Equatable {
  final List<ExpenseCategory> categories;

  /// Tăng mỗi lần nạp lại, để widget `watch` vẽ lại cả khi chỉ đổi icon/màu
  /// (ExpenseCategory không so sánh theo giá trị).
  final int revision;

  const CategoryState({this.categories = const [], this.revision = 0});

  List<ExpenseCategory> ofType({required bool isIncome}) =>
      categories.where((c) => c.isIncome == isIncome).toList();

  @override
  List<Object?> get props => [revision];
}

/// Cubit quản lý danh mục thu/chi.
///
/// Mỗi lần DB đổi thì nạp lại và cập nhật [CategoryRegistry] — nơi
/// `getCategoryById()` tra cứu đồng bộ trong build().
class CategoryCubit extends Cubit<CategoryState> {
  final CategoryRepository _repo;
  StreamSubscription? _watcher;

  CategoryCubit({CategoryRepository? repository})
      : _repo = repository ?? CategoryRepository(),
        super(CategoryState(categories: CategoryRegistry.all)) {
    _watcher = _repo.watchChanges().listen((_) => load());
  }

  Future<void> load() async {
    final categories = await _repo.getAll();
    CategoryRegistry.replaceAll(categories);
    if (isClosed) return;
    emit(CategoryState(
      categories: categories,
      revision: state.revision + 1,
    ));
  }

  /// Tên trùng (không phân biệt hoa thường) với danh mục cùng loại khác?
  bool isNameTaken(String name, {required bool isIncome, String? exceptId}) {
    final normalized = name.trim().toLowerCase();
    return state.categories.any((c) =>
        c.isIncome == isIncome &&
        c.id != exceptId &&
        c.name.trim().toLowerCase() == normalized);
  }

  Future<String> add({
    required String name,
    required String iconKey,
    required int colorValue,
    required bool isIncome,
  }) async {
    final key = await _repo.add(
      name: name.trim(),
      iconKey: iconKey,
      colorValue: colorValue,
      isIncome: isIncome,
    );
    await load();
    return key;
  }

  Future<void> edit(
    String id, {
    required String name,
    required String iconKey,
    required int colorValue,
  }) async {
    await _repo.update(
      id,
      name: name.trim(),
      iconKey: iconKey,
      colorValue: colorValue,
    );
    await load();
  }

  Future<void> setHidden(String id, bool hidden) async {
    await _repo.update(id, isHidden: hidden);
    await load();
  }

  /// Di chuyển danh mục trong nhóm cùng loại thu/chi.
  Future<void> reorderWithinType({
    required bool isIncome,
    required int oldIndex,
    required int newIndex,
  }) async {
    final group = state.ofType(isIncome: isIncome).map((c) => c.id).toList();
    if (oldIndex < 0 || oldIndex >= group.length) return;
    final moved = group.removeAt(oldIndex);
    group.insert(newIndex.clamp(0, group.length), moved);

    final others =
        state.ofType(isIncome: !isIncome).map((c) => c.id).toList();
    // Chi trước, thu sau — đúng thứ tự mặc định
    await _repo.reorder(isIncome ? [...others, ...group] : [...group, ...others]);
    await load();
  }

  Future<CategoryUsage> usageOf(String id) => _repo.usageOf(id);

  Future<void> delete(String id) async {
    await _repo.delete(id);
    await load();
  }

  @override
  Future<void> close() {
    _watcher?.cancel();
    return super.close();
  }
}
