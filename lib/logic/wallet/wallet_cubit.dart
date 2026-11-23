import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/wallets.dart';
import '../../data/repositories/wallet_repository.dart';

extension WatchWallets on BuildContext {
  /// Gọi đầu `build()` của widget có hiển thị tên/icon ví qua
  /// getWalletByKey(): vẽ lại khi người dùng sửa ví.
  void watchWallets() => watch<WalletCubit>();
}

class WalletState extends Equatable {
  final List<WalletInfo> wallets;
  final int revision;

  const WalletState({this.wallets = const [], this.revision = 0});

  List<WalletInfo> get active => wallets.where((w) => !w.isArchived).toList();

  @override
  List<Object?> get props => [revision];
}

/// Cubit danh sách ví. Số dư từng ví do ExpenseCubit tính (cần duyệt giao
/// dịch), cubit này chỉ quản lý thông tin ví.
class WalletCubit extends Cubit<WalletState> {
  final WalletRepository _repo;
  StreamSubscription? _watcher;

  WalletCubit({WalletRepository? repository})
      : _repo = repository ?? WalletRepository(),
        super(WalletState(wallets: WalletRegistry.all)) {
    _watcher = _repo.watchChanges().listen((_) => load());
  }

  Future<void> load() async {
    final wallets = await _repo.getAll();
    WalletRegistry.replaceAll(wallets);
    if (isClosed) return;
    emit(WalletState(wallets: wallets, revision: state.revision + 1));
  }

  bool isNameTaken(String name, {String? exceptKey}) {
    final normalized = name.trim().toLowerCase();
    return state.wallets.any((w) =>
        w.key != exceptKey && w.name.trim().toLowerCase() == normalized);
  }

  Future<String> add({
    required String name,
    required String iconKey,
    required int colorValue,
    required double initialBalance,
  }) async {
    final key = await _repo.add(
      name: name.trim(),
      iconKey: iconKey,
      colorValue: colorValue,
      initialBalance: initialBalance,
    );
    await load();
    return key;
  }

  Future<void> edit(
    String key, {
    required String name,
    required String iconKey,
    required int colorValue,
    required double initialBalance,
  }) async {
    await _repo.update(
      key,
      name: name.trim(),
      iconKey: iconKey,
      colorValue: colorValue,
      initialBalance: initialBalance,
    );
    await load();
  }

  Future<void> setArchived(String key, bool archived) async {
    await _repo.update(key, isArchived: archived);
    await load();
  }

  Future<int> usageCount(String key) => _repo.usageCount(key);

  Future<void> delete(String key) async {
    await _repo.delete(key);
    await load();
  }

  @override
  Future<void> close() {
    _watcher?.cancel();
    return super.close();
  }
}
