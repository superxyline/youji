import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/baike_api.dart';
import '../../services/steam_api.dart';
import '../../services/storage_service.dart';

/// 搜索页内部的数据源 tab（与记录的 SearchSource 解耦：3DM 单机/手游都存 threedm）。
enum _SearchTab { threedm, threedmMobile, steam }

/// 游戏搜索选择页（三源：3DM 单机 / 3DM 手游 / Steam 商店）。
/// 返回 [SteamGameDetail]：source == manual 表示用户选择"手动填写"。
class GameSearchPage extends StatefulWidget {
  const GameSearchPage({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<GameSearchPage> createState() => _GameSearchPageState();
}

class _GameSearchPageState extends State<GameSearchPage> {
  static const String _historyKey = 'search_history';
  static const int _historyMax = 10;

  final SteamApi _api = SteamApi();
  final BaikeApi _baike = BaikeApi();
  final TextEditingController _ctrl = TextEditingController();

  _SearchTab _tab = _SearchTab.threedm;
  bool _loading = false;
  bool _searched = false;
  String? _error;
  List<SteamGameDetail> _items = const [];
  List<String> _history = const [];

  @override
  void initState() {
    super.initState();
    _ctrl.text = widget.initialQuery;
    _history = Get.find<StorageService>().getStringList(_historyKey);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _api.dispose();
    _baike.dispose();
    super.dispose();
  }

  /// 简介统一优先快懂百科（干净无推广），失败回退各源自带简介。
  Future<SteamGameDetail> _withBaikeDescription(SteamGameDetail detail) async {
    final desc = await _baike.description(detail.name);
    if (desc.isNotEmpty) {
      return detail.copyWith(description: desc);
    }
    return detail;
  }

  void _switchTab(_SearchTab t) {
    if (t == _tab) return;
    setState(() {
      _tab = t;
      _error = null;
    });
    // 已有关键词时切源立即重搜，体验更顺
    if (_ctrl.text.trim().isNotEmpty && _searched) {
      _doSearch();
    }
  }

  void _rememberHistory(String term) {
    final next = [term, ..._history.where((e) => e != term)];
    if (next.length > _historyMax) {
      next.removeRange(_historyMax, next.length);
    }
    _history = next;
    Get.find<StorageService>().setStringList(_historyKey, next);
  }

  void _clearHistory() {
    setState(() => _history = const []);
    Get.find<StorageService>().setStringList(_historyKey, []);
  }

  Future<void> _doSearch() async {
    final term = _ctrl.text.trim();
    if (term.isEmpty || _loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _searched = true;
      _error = null;
    });
    try {
      final items = switch (_tab) {
        _SearchTab.steam => await _api.search(term),
        _SearchTab.threedm => await _api.search3dm(term, type: '1'),
        _SearchTab.threedmMobile => await _api.search3dm(term, type: '2'),
      };
      _rememberHistory(term);
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _items = const [];
        _error = '搜索失败：$e';
        _loading = false;
      });
    }
  }

  /// 选中：3DM 条目抓专区页补发售日期（简介兜底），再由快懂百科覆盖简介；
  /// Steam 条目拉 appdetails 补大封面/发售日期/官方简介，再由快懂百科覆盖简介。
  Future<void> _pick(SteamGameDetail item) async {
    if (_loading) return;
    setState(() => _loading = true);
    SteamGameDetail detail;
    if (item.source == SearchSource.threedm) {
      try {
        detail = await _api.threeDmDetail(item);
      } catch (_) {
        detail = item;
      }
    } else {
      SteamGameDetail? d;
      try {
        d = await _api.details(item.appId);
      } catch (_) {
        d = null;
      }
      detail = d ?? item;
    }
    // 简介统一优先快懂百科（无推广），抓不到则保留各源自带简介
    try {
      detail = await _withBaikeDescription(detail);
    } catch (_) {
      // 快懂百科不可达时静默保留原简介
    }
    if (!mounted) return;
    setState(() => _loading = false);
    Get.back<SteamGameDetail>(result: detail);
  }

  void _manual() {
    Get.back<SteamGameDetail>(
      result: SteamGameDetail(
        appId: 0,
        name: '',
        headerImage: '',
        source: SearchSource.manual,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: widget.initialQuery.isEmpty,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _doSearch(),
          decoration: const InputDecoration(
            hintText: '搜索游戏名…',
            isDense: true,
          ),
        ),
        actions: [
          IconButton(
            tooltip: '手动填写（不匹配任何源）',
            icon: const Icon(Icons.edit_note),
            onPressed: _manual,
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: _doSearch,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SegmentedButton<_SearchTab>(
              segments: const [
                ButtonSegment(
                  value: _SearchTab.threedm,
                  label: Text('3DM 单机'),
                  icon: Icon(Icons.sports_esports, size: 16),
                ),
                ButtonSegment(
                  value: _SearchTab.threedmMobile,
                  label: Text('3DM 手游'),
                  icon: Icon(Icons.smartphone, size: 16),
                ),
                ButtonSegment(
                  value: _SearchTab.steam,
                  label: Text('Steam'),
                  icon: Icon(Icons.computer, size: 16),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => _switchTab(s.first),
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          _buildBody(scheme),
          if (_loading)
            const Positioned.fill(
              child: ColoredBox(
                color: Colors.black26,
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(ColorScheme scheme) {
    if (!_searched) {
      return _buildIdle(scheme);
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 48, color: scheme.error),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
            TextButton(onPressed: _doSearch, child: const Text('重试')),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Text(
          '没有找到相关游戏，可切数据源或点右上角手动填写',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return ListView.separated(
      itemCount: _items.length,
      separatorBuilder: (_, _) => Divider(
        height: 1,
        indent: 84,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
      ),
      itemBuilder: (context, i) {
        final item = _items[i];
        final subtitle = item.source == SearchSource.threedm
            ? [
                if (item.typeText.isNotEmpty) '类型：${item.typeText}',
                if (item.platforms.isNotEmpty) '平台：${item.platforms.join(' ')}',
              ].join('  ')
            : 'Steam AppID ${item.appId}';
        return ListTile(
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 64,
              height: 36,
              child: item.headerImage.isEmpty
                  ? ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: const Icon(
                        Icons.videogame_asset_outlined,
                        size: 18,
                      ),
                    )
                  : CachedNetworkImage(
                      imageUrl: item.headerImage,
                      fit: BoxFit.cover,
                      httpHeaders: SteamApi.imageHeaders,
                    ),
            ),
          ),
          title: Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14),
          ),
          subtitle: subtitle.isEmpty
              ? null
              : Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
          onTap: () => _pick(item),
        );
      },
    );
  }

  Widget _buildIdle(ColorScheme scheme) {
    if (_history.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search,
              size: 48,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 8),
            Text(
              '输入游戏名开始搜索（默认 3DM 单机，可切手游/Steam）',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      children: [
        Row(
          children: [
            Icon(
              Icons.history,
              size: 16,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              '最近搜索',
              style: TextStyle(
                fontSize: 12,
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: _clearHistory,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('清空', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final term in _history)
              ActionChip(
                label: Text(term, style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  _ctrl.text = term;
                  _doSearch();
                },
              ),
          ],
        ),
      ],
    );
  }
}
