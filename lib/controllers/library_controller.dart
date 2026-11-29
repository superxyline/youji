import 'package:get/get.dart';

import '../models/game_record.dart';
import '../services/cover_store.dart';
import '../services/storage_service.dart';

/// 首页排序模式。
enum SortMode { smart, clearDate, name }

/// 游戏库控制器：CRUD + 状态筛选 + 关键字过滤 + 展示排序 + 备份合并。
class LibraryController extends GetxController {
  final records = RxList<GameRecord>();
  final statusFilter = Rxn<GameStatus>();
  final keyword = ''.obs;

  /// 首页视图模式：false=卡片网格（默认），true=列表。持久化。
  final listView = false.obs;

  /// 排序模式，持久化。
  final sortMode = SortMode.smart.obs;

  static const String _sortKey = 'home_sort_mode';

  @override
  void onInit() {
    super.onInit();
    records.assignAll(Get.find<StorageService>().load());
    _migrateDirtyDescriptions();
    listView.value = Get.find<StorageService>().getBool('home_list_view');
    sortMode.value = SortMode
        .values[Get.find<StorageService>().getInt(_sortKey) %
            SortMode.values.length];
  }

  /// 一次性数据清洗：早期版本可能存入 3DM 推广句简介
  /// （"3DMxxx专区提供了…"句式），置空处理。
  void _migrateDirtyDescriptions() {
    final dirty = records
        .where((e) =>
            e.description.contains('专区提供') ||
            e.description.startsWith('3DM'))
        .toList();
    if (dirty.isEmpty) return;
    for (final e in dirty) {
      e.description = '';
    }
    Get.find<StorageService>().saveAll(records);
  }

  void toggleViewMode() {
    listView.value = !listView.value;
    Get.find<StorageService>().setBool('home_list_view', listView.value);
  }

  /// 设置排序模式并持久化。
  void setSortMode(SortMode m) {
    sortMode.value = m;
    Get.find<StorageService>().setInt(_sortKey, m.index);
  }

  /// 展示顺序按 [SortMode]：
  /// smart = 正在玩 > 已通关 > 想玩 > 已弃坑，组内时间倒序；
  /// clearDate = 有通关时间的在前按通关时间倒序，其余按更新时间在后；
  /// name = 名称字母序。
  static const Map<GameStatus, int> _statusOrder = {
    GameStatus.playing: 0,
    GameStatus.completed: 1,
    GameStatus.wishlist: 2,
    GameStatus.abandoned: 3,
  };

  int _compare(GameRecord a, GameRecord b) {
    switch (sortMode.value) {
      case SortMode.smart:
        final byStatus =
            (_statusOrder[a.status] ?? 9).compareTo(_statusOrder[b.status] ?? 9);
        if (byStatus != 0) return byStatus;
        final ta = a.status == GameStatus.completed
            ? (a.clearDate ?? a.updatedAt)
            : a.updatedAt;
        final tb = b.status == GameStatus.completed
            ? (b.clearDate ?? b.updatedAt)
            : b.updatedAt;
        return tb.compareTo(ta);
      case SortMode.clearDate:
        final ta = a.clearDate;
        final tb = b.clearDate;
        if (ta != null && tb != null) return tb.compareTo(ta);
        if (ta != null) return -1;
        if (tb != null) return 1;
        return b.updatedAt.compareTo(a.updatedAt);
      case SortMode.name:
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    }
  }

  List<GameRecord> get filtered {
    Iterable<GameRecord> list = records;
    final f = statusFilter.value;
    if (f != null) {
      list = list.where((e) => e.status == f);
    }
    final q = keyword.value.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((e) => e.name.toLowerCase().contains(q));
    }
    return list.toList()..sort(_compare);
  }

  Map<GameStatus, int> get countByStatus => {
        for (final s in GameStatus.values)
          s: records.where((e) => e.status == s).length,
      };

  Future<void> save(GameRecord record) async {
    record.updatedAt = DateTime.now();
    final i = records.indexWhere((e) => e.id == record.id);
    if (i >= 0) {
      records[i] = record;
    } else {
      records.insert(0, record);
    }
    await Get.find<StorageService>().saveAll(records);
  }

  Future<void> remove(String id) async {
    final r = records.firstWhereOrNull((e) => e.id == id);
    if (r != null && r.coverPath.isNotEmpty) {
      CoverStore.delete(r.coverPath);
    }
    records.removeWhere((e) => e.id == id);
    await Get.find<StorageService>().saveAll(records);
  }

  /// 合并导入：按 id 匹配，冲突时保留 updatedAt 较新的一条。
  /// 返回统计 {added, updated, skipped}。
  Map<String, int> mergeImport(List<GameRecord> incoming) {
    var added = 0;
    var updated = 0;
    var skipped = 0;
    for (final r in incoming) {
      final i = records.indexWhere((e) => e.id == r.id);
      if (i < 0) {
        records.add(r);
        added++;
      } else if (r.updatedAt.isAfter(records[i].updatedAt)) {
        records[i] = r;
        updated++;
      } else {
        skipped++;
      }
    }
    return {'added': added, 'updated': updated, 'skipped': skipped};
  }
}
