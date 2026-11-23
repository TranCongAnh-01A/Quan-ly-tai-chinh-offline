import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:isar_community/isar.dart';
import 'package:mone_jour/services/database_service.dart';

/// Chạy test với Isar THẬT (không mock) trong thư mục tạm.
///
/// Thư viện native lấy từ gói isar_community_flutter_libs có sẵn trong pub
/// cache. Máy không có bản cho hệ điều hành đang chạy thì test tự bỏ qua.
class RealIsar {
  RealIsar._();

  static bool _coreReady = false;

  /// Gọi trong setUpAll. Trả về lý do bỏ qua, null nếu dùng được.
  static Future<String?> initCore() async {
    if (_coreReady) return null;
    final lib = await nativeLibraryPath();
    if (lib == null) return 'Không tìm thấy thư viện Isar native cho máy này';
    await Isar.initializeIsarCore(libraries: {Abi.current(): lib});
    _coreReady = true;
    return null;
  }

  /// Mở 1 DB mới tinh và gắn vào DatabaseService cho repository dùng.
  static Future<(Isar, Directory)> open() async {
    final dir = await Directory.systemTemp.createTemp('monejour_test');
    final isar = await Isar.open(
      DatabaseService.schemas,
      directory: dir.path,
      name: 'test_${DateTime.now().microsecondsSinceEpoch}',
    );
    DatabaseService.useInstanceForTest(isar);
    return (isar, dir);
  }

  static Future<void> close(Isar isar, Directory dir) async {
    await isar.close(deleteFromDisk: true);
    DatabaseService.useInstanceForTest(null);
    await dir.delete(recursive: true);
  }

  static Future<String?> nativeLibraryPath() async {
    // `flutter test` không hỗ trợ Isolate.resolvePackageUri → đọc thẳng
    // package_config.json để tìm thư mục của gói.
    final config = File('.dart_tool/package_config.json');
    if (!config.existsSync()) return null;
    final packages = (jsonDecode(await config.readAsString())
        as Map<String, dynamic>)['packages'] as List<dynamic>;
    final entry = packages.cast<Map<String, dynamic>>().where(
          (p) => p['name'] == 'isar_community_flutter_libs',
        );
    if (entry.isEmpty) return null;

    var rootUri = entry.first['rootUri'] as String;
    if (!rootUri.endsWith('/')) rootUri = '$rootUri/';
    final root = config.parent.uri.resolve(rootUri);
    final candidates = {
      Abi.windowsX64: root.resolve('windows/libisar.dll'),
      Abi.linuxX64: root.resolve('linux/libisar.so'),
    };
    final uri = candidates[Abi.current()];
    if (uri == null) return null;
    final path = File.fromUri(uri).path;
    return File(path).existsSync() ? path : null;
  }
}
