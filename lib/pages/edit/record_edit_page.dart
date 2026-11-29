import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';

import '../../controllers/library_controller.dart';
import '../../models/game_record.dart';
import '../../services/cover_store.dart';
import '../../services/steam_api.dart';
import '../widgets/cover_view.dart';
import 'game_search_page.dart';

/// 记录编辑页：新建（可带 Steam 详情自动填充）或编辑已有记录。
/// 封面始终可点击重新搜索匹配（封面失效时的修复入口）。
class RecordEditPage extends StatefulWidget {
  const RecordEditPage({super.key, this.record, this.detail});

  final GameRecord? record;
  final SteamGameDetail? detail;

  @override
  State<RecordEditPage> createState() => _RecordEditPageState();
}

class _RecordEditPageState extends State<RecordEditPage> {
  static const List<String> _presetPlatforms = [
    'PC',
    'PS5',
    'PS4',
    'XSX',
    'Xbox One',
    'Switch',
    '掌机',
    '手机',
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _platformCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _descCtrl;

  GameStatus _status = GameStatus.playing;
  DateTime? _clearDate;
  DateTime? _startDate;
  String _coverUrl = '';
  String _coverPath = '';
  int? _steamAppId;
  String _releaseDateText = '';
  int _rating = 0;
  bool _platinum = false;

  /// 新建流程也提前定 id：选本地图后立即以 id 命名拷贝进私有目录。
  late final String _recordId;

  bool get _isNew => widget.record == null;

  bool get _hasCover => _coverPath.isNotEmpty || _coverUrl.isNotEmpty;

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    final d = widget.detail;
    _recordId = r?.id ??
        DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    _nameCtrl = TextEditingController(text: r?.name ?? d?.name ?? '');
    _platformCtrl = TextEditingController(text: r?.platform ?? '');
    // 手动输入平台时同步刷新预设 chips 的选中态
    _platformCtrl.addListener(() => setState(() {}));
    _noteCtrl = TextEditingController(text: r?.note ?? '');
    _descCtrl = TextEditingController(text: r?.description ?? d?.description ?? '');
    _status = r?.status ?? GameStatus.playing;
    _clearDate = r?.clearDate;
    _startDate = r?.startDate;
    _rating = r?.rating ?? 0;
    _platinum = r?.platinum ?? false;
    _coverUrl = r?.coverUrl ?? d?.headerImage ?? '';
    _coverPath = r?.coverPath ?? '';
    _steamAppId = r?.steamAppId ??
        (d != null && d.source == SearchSource.steam && d.appId > 0
            ? d.appId
            : null);
    _releaseDateText = r?.releaseDateText ?? d?.releaseDateText ?? '';
    if (_status == GameStatus.completed && _clearDate == null) {
      _clearDate = DateTime.now();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _platformCtrl.dispose();
    _noteCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  /// 封面点击 → 三选一：搜索网络封面 / 相册选图 / 清除。
  Future<void> _onCoverTap() async {
    final scheme = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('搜索网络封面（Steam / 3DM）'),
              onTap: () {
                Navigator.of(ctx).pop();
                _changeCover();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('从手机相册选择'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickLocalCover();
              },
            ),
            ListTile(
              leading: const Icon(Icons.link),
              title: const Text('手动输入图片链接'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickUrlCover();
              },
            ),
            if (_hasCover)
              ListTile(
                leading: Icon(Icons.delete_outline, color: scheme.error),
                title: Text('清除封面', style: TextStyle(color: scheme.error)),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _coverPath = '';
                    _coverUrl = '';
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  /// 手动输入图片链接：任意网站复制的图片 URL 直接当封面。
  Future<void> _pickUrlCover() async {
    final ctrl = TextEditingController(text: _coverUrl);
    final url = await Get.dialog<String>(
      AlertDialog(
        title: const Text('图片链接'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: '粘贴图片 URL（http/https）',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back<String>(result: null),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () =>
                Get.back<String>(result: ctrl.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (url == null || url.isEmpty) return;
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      Get.snackbar('链接无效', '请输入 http/https 开头的图片地址');
      return;
    }
    setState(() {
      _coverUrl = url;
      _coverPath = '';
    });
  }

  /// 相册选图：拷贝进应用私有目录（以记录 id 命名），不依赖相册原图。
  Future<void> _pickLocalCover() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      final src = files.singleOrNull?.path;
      if (src == null) return;
      final dst = CoverStore.file('$_recordId.jpg');
      await File(src).copy(dst.path);
      setState(() => _coverPath = '$_recordId.jpg');
    } catch (e) {
      Get.snackbar('选择图片失败', '$e');
    }
  }

  /// 重新搜索匹配封面：按当前游戏名预填搜索词，选中后同步名称与发售日期。
  Future<void> _changeCover() async {
    final detail = await Get.to<SteamGameDetail>(
      () => GameSearchPage(initialQuery: _nameCtrl.text),
    );
    if (detail == null || detail.source == SearchSource.manual) return;
    setState(() {
      _coverUrl = detail.headerImage;
      // 网络封面优先级低于本地图：匹配网络图时清掉本地引用
      _coverPath = '';
      _steamAppId = detail.appId;
      _nameCtrl.text = detail.name;
      _releaseDateText = detail.releaseDateText;
      // 重搜匹配到新游戏时简介跟随更新；新简介为空则保留用户已填内容
      if (detail.description.isNotEmpty) {
        _descCtrl.text = detail.description;
      }
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _clearDate ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 2),
      helpText: '选择通关日期',
    );
    if (picked != null) {
      setState(() => _clearDate = picked);
    }
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate ?? now,
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 2),
      helpText: '选择开始游玩日期',
    );
    if (picked != null) {
      setState(() => _startDate = picked);
    }
  }

  void _onStatusChanged(GameStatus s) {
    setState(() {
      _status = s;
      if (s == GameStatus.completed && _clearDate == null) {
        _clearDate = DateTime.now();
      }
    });
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('请填写游戏名')));
      return;
    }
    final lib = Get.find<LibraryController>();
    final record = widget.record ??
        GameRecord(
          id: _recordId,
          name: name,
        );
    record
      ..name = name
      ..coverUrl = _coverUrl
      ..coverPath = _coverPath
      ..status = _status
      ..clearDate =
          _status == GameStatus.completed ? (_clearDate ?? DateTime.now()) : null
      ..startDate = _startDate
      ..rating = _rating
      ..platinum = _platinum && _status == GameStatus.completed
      ..platform = _platformCtrl.text.trim()
      ..note = _noteCtrl.text.trim()
      ..description = _descCtrl.text.trim()
      ..steamAppId = (_steamAppId != null && _steamAppId! > 0) ? _steamAppId : null
      ..releaseDateText = _releaseDateText;
    await lib.save(record);
    if (mounted) {
      Get.back<void>();
    }
  }

  Future<void> _delete() async {
    final r = widget.record!;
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
      await Get.find<LibraryController>().remove(r.id);
      if (mounted) {
        Get.back<void>();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? '添加游戏' : '编辑记录'),
        actions: [
          if (!_isNew)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _buildCoverPicker(scheme),
          const SizedBox(height: 8),
          if (_releaseDateText.isNotEmpty)
            Text(
              '发售日期：$_releaseDateText',
              style: TextStyle(
                fontSize: 11,
                color: scheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 16),
          _sectionLabel('状态'),
          _buildStatusChips(scheme),
          const SizedBox(height: 16),
          _sectionLabel('我的评分'),
          _buildRating(scheme),
          const SizedBox(height: 16),
          _sectionLabel('游戏名'),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              hintText: '可手动输入，不一定来自 Steam',
            ),
          ),
          const SizedBox(height: 16),
          _sectionLabel('游玩区间'),
          _buildDateTile(
            scheme,
            icon: Icons.play_circle_outline,
            label: _startDate == null ? '开始日期（可选）' : '开始：${_formatDate(_startDate!)}',
            empty: _startDate == null,
            onTap: _pickStartDate,
            onClear: _startDate == null ? null : () => setState(() => _startDate = null),
          ),
          const SizedBox(height: 8),
          if (_status == GameStatus.completed) ...[
            _buildDateTile(
              scheme,
              icon: Icons.flag_outlined,
              label: _clearDate == null
                  ? '通关日期（必填）'
                  : '通关：${_formatDate(_clearDate!)}',
              empty: _clearDate == null,
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: Text(
                  '🏆 白金 / 100% 达成',
                  style: TextStyle(
                    fontSize: 12,
                    color: _platinum ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
                selected: _platinum,
                visualDensity: VisualDensity.compact,
                onSelected: (v) => setState(() => _platinum = v),
              ),
            ),
          ] else
            Text(
              '切到“已通关”后填写通关日期与白金标记',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: 16),
          _sectionLabel('通关平台'),
          _buildPlatformChips(scheme),
          const SizedBox(height: 8),
          TextField(
            controller: _platformCtrl,
            decoration: const InputDecoration(
              hintText: '可直接输入，如 PS5、Switch OLED',
            ),
          ),
          const SizedBox(height: 16),
          _sectionLabel('简介'),
          TextField(
            controller: _descCtrl,
            maxLines: 5,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(
              hintText: '选中游戏后自动填充（Steam 官方简介 / 3DM 专区介绍），可修改',
            ),
          ),
          const SizedBox(height: 16),
          _sectionLabel('备注'),
          TextField(
            controller: _noteCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: '可选，如：二周目、白金达成',
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('保存')),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildCoverPicker(ColorScheme scheme) {
    return GestureDetector(
      onTap: _onCoverTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 160,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CoverView(
                coverPath: _coverPath,
                coverUrl: _coverUrl,
                emptyPlaceholder: _coverPlaceholder(scheme, false),
                brokenPlaceholder: _coverPlaceholder(scheme, true),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  color: Colors.black.withValues(alpha: 0.45),
                  alignment: Alignment.center,
                  child: const Text(
                    '点击：搜索网络封面 / 相册选图 / 清除',
                    style: TextStyle(fontSize: 11, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coverPlaceholder(ColorScheme scheme, bool broken) {
    return Container(
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            broken
                ? Icons.image_not_supported_outlined
                : Icons.add_photo_alternate_outlined,
            size: 30,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 6),
          Text(
            broken ? '封面已失效，点击重新搜索' : '尚未设置封面\n点击搜索游戏自动获取',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: scheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChips(ColorScheme scheme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in GameStatus.values)
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _onStatusChanged(s),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _status == s
                    ? s.color.withValues(alpha: 0.16)
                    : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _status == s ? s.color : Colors.transparent),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    s.icon,
                    size: 14,
                    color: _status == s ? s.color : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    s.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _status == s ? s.color : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPlatformChips(ColorScheme scheme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final p in _presetPlatforms)
          ChoiceChip(
            label: Text(p, style: const TextStyle(fontSize: 12)),
            selected: _platformCtrl.text == p,
            visualDensity: VisualDensity.compact,
            onSelected: (sel) => setState(() {
              _platformCtrl.text = sel ? p : '';
            }),
          ),
      ],
    );
  }

  Widget _buildDateTile(
    ColorScheme scheme, {
    required IconData icon,
    required String label,
    required bool empty,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: empty ? scheme.onSurfaceVariant : null,
                ),
              ),
            ),
            if (onClear != null)
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 16),
                color: scheme.onSurfaceVariant,
                onPressed: onClear,
              )
            else
              Icon(Icons.chevron_right, size: 18, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  Widget _buildRating(ColorScheme scheme) {
    return Row(
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 28,
            icon: Icon(
              i <= _rating ? Icons.star_rounded : Icons.star_outline_rounded,
              color: i <= _rating ? Colors.amber : scheme.onSurfaceVariant,
            ),
            onPressed: () => setState(() => _rating = _rating == i ? 0 : i),
          ),
        const SizedBox(width: 4),
        Text(
          _rating > 0 ? '$_rating / 5' : '未评分（再点当前星可清除）',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  String _formatDate(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
