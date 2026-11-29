import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../controllers/library_controller.dart';
import '../models/game_record.dart';
import '../services/excel_export.dart';
import '../services/steam_api.dart';
import '../services/storage_service.dart';
import 'edit/game_search_page.dart';
import 'edit/record_edit_page.dart';
import 'statistics_page.dart';
import 'widgets/game_card.dart';
import 'widgets/game_list_tile.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final LibraryController _library = Get.find<LibraryController>();
  final TextEditingController _searchCtrl = TextEditingController();
  bool _searchMode = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() => _searchMode = !_searchMode);
    if (!_searchMode) {
      _searchCtrl.clear();
      _library.keyword.value = '';
    }
  }

  /// 添加流程：先搜索选择游戏（可手动填写），再进编辑页补通关信息。
  Future<void> _addGame() async {
    final detail = await Get.to<SteamGameDetail>(() => const GameSearchPage());
    if (detail == null) return;
    if (detail.source == SearchSource.manual) {
      await Get.to<void>(() => const RecordEditPage());
    } else {
      await Get.to<void>(() => RecordEditPage(detail: detail));
    }
  }

  void _openRecord(GameRecord r) {
    Get.to<void>(() => RecordEditPage(record: r));
  }

  /// 导出备份：写临时 JSON 文件后唤起系统分享（用户自选存放位置）。
  Future<void> _exportBackup() async {
    try {
      final json =
          Get.find<StorageService>().exportJson(_library.records.toList());
      final dir = await getTemporaryDirectory();
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour}${now.minute}';
      final f = File('${dir.path}/game_tracker_backup_$stamp.json');
      await f.writeAsString(json);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path)],
          text: '通关记录备份（${_library.records.length} 条）',
        ),
      );
    } catch (e) {
      Get.snackbar('导出失败', '$e');
    }
  }

  /// 导入备份：文件选择器选 JSON，按"新者胜"合并。
  Future<void> _importBackup() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      final path = files.singleOrNull?.path;
      if (path == null) return;
      final List<GameRecord> incoming;
      try {
        incoming = Get.find<StorageService>()
            .parseBackupJson(await File(path).readAsString());
      } on FormatException catch (e) {
        Get.snackbar('导入失败', '文件格式无效：${e.message}');
        return;
      }
      final ok = await Get.dialog<bool>(
        AlertDialog(
          title: const Text('导入备份'),
          content:
              Text('解析到 ${incoming.length} 条记录，将与现有记录按"新者胜"合并，继续吗？'),
          actions: [
            TextButton(
              onPressed: () => Get.back<bool>(result: false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Get.back<bool>(result: true),
              child: const Text('导入'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      final stat = _library.mergeImport(incoming);
      if ((stat['added'] ?? 0) + (stat['updated'] ?? 0) > 0) {
        await Get.find<StorageService>().saveAll(_library.records);
      }
      Get.snackbar(
        '导入完成',
        '新增 ${stat['added']}，更新 ${stat['updated']}，跳过 ${stat['skipped']}',
      );
    } catch (e) {
      Get.snackbar('导入失败', '$e');
    }
  }

  /// 导出 Excel：按当前筛选+排序结果生成美化表格后分享。
  Future<void> _exportExcel() async {
    try {
      final list = _library.filtered.toList();
      final bytes = buildExcelBytes(list);
      final dir = await getTemporaryDirectory();
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final f = File('${dir.path}/游记_通关记录_$stamp.xlsx');
      await f.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path)],
          text: '通关记录 Excel（${list.length} 条）',
        ),
      );
    } catch (e) {
      Get.snackbar('导出失败', '$e');
    }
  }

  void _onMenu(String value) {
    switch (value) {
      case 'stats':
        Get.to<void>(() => const StatisticsPage());
      case 'export':
        _exportBackup();
      case 'excel':
        _exportExcel();
      case 'import':
        _importBackup();
    }
  }

  String _sortLabel(SortMode m) => switch (m) {
        SortMode.smart => '智能排序（状态优先）',
        SortMode.clearDate => '按通关时间倒序',
        SortMode.name => '按名称 A-Z',
      };

  IconData _sortIcon(SortMode m) => switch (m) {
        SortMode.smart => Icons.auto_awesome,
        SortMode.clearDate => Icons.schedule,
        SortMode.name => Icons.sort_by_alpha,
      };

  void _showRecordMenu(GameRecord r) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('编辑'),
              onTap: () {
                Navigator.of(ctx).pop();
                _openRecord(r);
              },
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: scheme.error),
              title: Text('删除', style: TextStyle(color: scheme.error)),
              onTap: () {
                Navigator.of(ctx).pop();
                _confirmDelete(r);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(GameRecord r) async {
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('删除记录'),
        content: Text('确定删除《${r.name}》的记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Get.back<bool>(result: false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Get.back<bool>(result: true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _library.remove(r.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: PopupMenuButton<String>(
          tooltip: '更多',
          onSelected: _onMenu,
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'stats',
              child: Row(
                children: [
                  Icon(Icons.bar_chart, size: 20),
                  SizedBox(width: 12),
                  Text('统计与时间线'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'export',
              child: Row(
                children: [
                  Icon(Icons.ios_share, size: 20),
                  SizedBox(width: 12),
                  Text('导出备份'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'excel',
              child: Row(
                children: [
                  Icon(Icons.table_view, size: 20),
                  SizedBox(width: 12),
                  Text('导出 Excel 表格'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'import',
              child: Row(
                children: [
                  Icon(Icons.file_open_outlined, size: 20),
                  SizedBox(width: 12),
                  Text('导入备份'),
                ],
              ),
            ),
          ],
        ),
        title: _searchMode
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (v) => _library.keyword.value = v,
                decoration: const InputDecoration(
                  hintText: '按游戏名过滤…',
                  isDense: true,
                ),
              )
            : const Text('游记'),
        actions: [
          Obx(() => IconButton(
                tooltip: _library.listView.value ? '切换到卡片视图' : '切换到列表视图',
                icon: Icon(
                  _library.listView.value
                      ? Icons.grid_view_rounded
                      : Icons.view_list_rounded,
                ),
                onPressed: _library.toggleViewMode,
              )),
          IconButton(
            onPressed: _toggleSearch,
            icon: Icon(_searchMode ? Icons.close : Icons.search),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildStatusFilter(),
          Expanded(
            child: Obx(() {
              final list = _library.filtered;
              if (list.isEmpty) {
                return _buildEmpty();
              }
              if (_library.listView.value) {
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final r = list[i];
                    return GameListTile(
                      record: r,
                      onTap: () => _openRecord(r),
                      onLongPress: () => _showRecordMenu(r),
                    );
                  },
                );
              }
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 190,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.14,
                ),
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final r = list[i];
                  return GameCard(
                    record: r,
                    onTap: () => _openRecord(r),
                    onLongPress: () => _showRecordMenu(r),
                  );
                },
              );
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addGame,
        icon: const Icon(Icons.add),
        label: const Text('添加游戏'),
      ),
    );
  }

  Widget _buildStatusFilter() {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Obx(() {
              final counts = _library.countByStatus;
              final current = _library.statusFilter.value;
              final scheme = Theme.of(context).colorScheme;
              return ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                children: [
                  _filterChip(
                    scheme,
                    selected: current == null,
                    label: '全部 ${_library.records.length}',
                    color: scheme.primary,
                    onTap: () => _library.statusFilter.value = null,
                  ),
                  const SizedBox(width: 8),
                  for (final s in GameStatus.values) ...[
                    _filterChip(
                      scheme,
                      selected: current == s,
                      label: '${s.label} ${counts[s] ?? 0}',
                      color: s.color,
                      onTap: () =>
                          _library.statusFilter.value = current == s ? null : s,
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              );
            }),
          ),
          Obx(() {
            final m = _library.sortMode.value;
            final scheme = Theme.of(context).colorScheme;
            return PopupMenuButton<SortMode>(
              tooltip: '排序方式',
              icon: Icon(_sortIcon(m), size: 20),
              initialValue: m,
              onSelected: _library.setSortMode,
              itemBuilder: (_) => [
                for (final sm in SortMode.values)
                  PopupMenuItem(
                    value: sm,
                    child: Row(
                      children: [
                        Icon(
                          _sortIcon(sm),
                          size: 16,
                          color: sm == m
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _sortLabel(sm),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        if (sm == m)
                          Icon(Icons.check,
                              size: 16, color: scheme.primary),
                      ],
                    ),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _filterChip(
    ColorScheme scheme, {
    required bool selected,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.16)
              : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? color : Colors.transparent),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: selected ? color : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    final scheme = Theme.of(context).colorScheme;
    final q = _library.keyword.value.trim();
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.sports_esports_outlined,
            size: 56,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            q.isEmpty ? '还没有记录，点右下角添加第一款游戏' : '没有匹配“$q”的记录',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
