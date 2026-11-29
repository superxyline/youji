import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 本地封面存储：相册选图拷贝进应用私有 covers/ 目录，
/// 记录只存文件名（coverPath），不存相册原始路径（相册清理/换机会失效）。
class CoverStore {
  CoverStore._();

  static late final Directory _base;

  static Future<void> init() async {
    final doc = await getApplicationDocumentsDirectory();
    _base = Directory('${doc.path}/covers');
    if (!_base.existsSync()) {
      _base.createSync(recursive: true);
    }
  }

  static File file(String name) => File('${_base.path}/$name');

  static void delete(String name) {
    if (name.isEmpty) return;
    final f = file(name);
    if (f.existsSync()) f.deleteSync();
  }
}
