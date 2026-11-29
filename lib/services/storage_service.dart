import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_record.dart';

/// 本地持久化：shared_preferences 存一个 JSON 数组，单文件易导出备份。
/// 每条记录约 300B，上万条也在几 MB 内，加载/排序均无压力。
class StorageService extends GetxService {
  static const String _key = 'game_records_v1';

  late final SharedPreferences _prefs;

  Future<StorageService> init() async {
    _prefs = await SharedPreferences.getInstance();
    return this;
  }

  List<GameRecord> load() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return [
        for (final e in list)
          if (e is Map<String, dynamic>) GameRecord.fromJson(e),
      ];
    } catch (_) {
      // 数据损坏时不崩溃，返回空库等待重建
      return [];
    }
  }

  Future<void> saveAll(List<GameRecord> records) async {
    final raw = jsonEncode([for (final r in records) r.toJson()]);
    await _prefs.setString(_key, raw);
  }

  bool getBool(String key, {bool defaultValue = false}) =>
      _prefs.getBool(key) ?? defaultValue;

  Future<void> setBool(String key, bool value) => _prefs.setBool(key, value);

  int getInt(String key, {int defaultValue = 0}) =>
      _prefs.getInt(key) ?? defaultValue;

  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);

  List<String> getStringList(String key) =>
      _prefs.getStringList(key) ?? const [];

  Future<void> setStringList(String key, List<String> value) =>
      _prefs.setStringList(key, value);

  /// 导出备份 JSON：带元信息；导入时兼容旧版纯数组格式。
  String exportJson(List<GameRecord> records) => jsonEncode({
        'app': 'game_tracker',
        'version': 1,
        'exportedAt': DateTime.now().toIso8601String(),
        'records': [for (final r in records) r.toJson()],
      });

  /// 解析备份内容为记录列表（兼容 {records:[...]} 对象与纯数组两种格式）。
  /// 格式非法时抛 FormatException。
  List<GameRecord> parseBackupJson(String raw) {
    final decoded = jsonDecode(raw);
    final list = decoded is Map<String, dynamic>
        ? (decoded['records'] as List?)
        : decoded is List
            ? decoded
            : null;
    if (list == null) {
      throw const FormatException('备份文件缺少记录列表');
    }
    return [
      for (final e in list)
        if (e is Map<String, dynamic>) GameRecord.fromJson(e),
    ];
  }
}
