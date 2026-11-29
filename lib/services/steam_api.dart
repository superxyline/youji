import 'dart:convert';

import 'package:html_unescape/html_unescape.dart';
import 'package:http/http.dart' as http;

/// 搜索来源：Steam 商店 / 3DM 站内搜索 / 手动填写哨兵
enum SearchSource { steam, threedm, manual }

/// 搜索/详情统一载体：
/// - Steam 条目：appId 有效，选中后可再走 [SteamApi.details] 补大封面/发售日期/简介
/// - 3DM 条目：appId == 0，封面用搜索列表图（国区 CDN），选中后走 [SteamApi.threeDmDetail]
///   抓专区页补简介与发售日期
/// - 手动填写：source == [SearchSource.manual]
class SteamGameDetail {
  SteamGameDetail({
    required this.appId,
    required this.name,
    required this.headerImage,
    this.releaseDateText = '',
    this.platforms = const [],
    this.source = SearchSource.steam,
    this.typeText = '',
    this.description = '',
    this.detailUrl = '',
  });

  final int appId;
  final String name;
  final String headerImage;
  final String releaseDateText;
  final List<String> platforms;
  final SearchSource source;
  final String typeText;

  /// 游戏简介：Steam=short_description；3DM=专区页 JSON-LD description
  final String description;

  /// 3DM 专区页链接（二次抓取简介/发售日期用）
  final String detailUrl;

  /// 仅覆盖简介（快懂百科优先来源用）
  SteamGameDetail copyWith({String? description}) => SteamGameDetail(
        appId: appId,
        name: name,
        headerImage: headerImage,
        releaseDateText: releaseDateText,
        platforms: platforms,
        source: source,
        typeText: typeText,
        description: description ?? this.description,
        detailUrl: detailUrl,
      );
}

/// 游戏数据源：Steam 商店公开接口 + 3DM 站内搜索（均国内直连、免 key）。
/// 自用低频请求，串行调用即可。
class SteamApi {
  SteamApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final HtmlUnescape _unescape = HtmlUnescape();

  static const String _steamBase = 'https://store.steampowered.com';
  static const String _threeDmBase = 'https://so.3dmgame.com';
  static const String _ua = 'Mozilla/5.0 (game_tracker/0.0.1; personal use)';

  /// 封面图请求头：3DM 图床（img.3dmgame.com）校验 UA，裸请求 403；
  /// Steam CDN 不校验，带上无副作用。CachedNetworkImage 各处统一使用。
  static const Map<String, String> imageHeaders = {'User-Agent': _ua};

  // Steam 搜索结果页解析正则（storesearch 轻量接口中文匹配差，仅返回少量结果；
  // 搜索页 category1=998 为游戏类目，每页 50 条、相关度排序）
  static final RegExp _rowRe =
      RegExp(r'(<a[^>]*class="search_result_row[^"]*"[^>]*>)(.*?)</a>', dotAll: true);
  static final RegExp _appIdRe = RegExp(r'data-ds-appid="(\d+)');
  static final RegExp _titleRe = RegExp(r'<span class="title">([^<]*)</span>');
  static final RegExp _imgRe = RegExp(r'<img[^>]*src="(https://[^"]+)"');

  // 3DM 搜索结果页解析正则：
  // <div class="search_lis ..."><a class="bt">标题(em高亮切片)</a>
  //   <a class="img"><img/></a><ul class="info">类型/语言/更新/平台</ul></div>
  static final RegExp _tdBlockRe =
      RegExp(r'<div class="search_lis[^"]*">(.*?)</div>', dotAll: true);
  static final RegExp _tdTitleRe =
      RegExp(r'<a[^>]*class="bt"[^>]*>(.*?)</a>', dotAll: true);
  static final RegExp _tdImgRe =
      RegExp(r'<img[^>]*(?:data-src|src)="(https?://[^"]+)"');
  static final RegExp _tdTypeRe = RegExp(r'类型：(.*?)</p>');
  static final RegExp _tdPlatformRe = RegExp(r'平台：(.*?)</p>');
  // 专区页：bt 开头标签（其中含 href=专区链接）、JSON-LD 简介、发售首个平台日期
  static final RegExp _tdHeadRe = RegExp(r'<a[^>]*class="bt"[^>]*>');
  static final RegExp _hrefRe = RegExp(r'href="([^"]+)"');
  static final RegExp _tdJsonLdDescRe = RegExp(r'"description":\s*"([^"]{40,})"');
  static final RegExp _tdReleaseRe =
      RegExp(r'发售：<span[^>]*>\s*<a>([^<]+)</a>');
  static final RegExp _td3dmAdRe = RegExp(r'[，。,]\s*3DM');

  /// Steam 搜索（中文界面，走搜索结果页解析）。
  Future<List<SteamGameDetail>> search(String term) async {
    final t = term.trim();
    if (t.isEmpty) return [];
    final uri = Uri.parse('$_steamBase/search/results').replace(queryParameters: {
      'term': t,
      'l': 'schinese',
      'cc': 'CN',
      'category1': '998', // 仅游戏类目
    });
    final resp = await _client
        .get(uri, headers: const {'User-Agent': _ua})
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('搜索失败（HTTP ${resp.statusCode}）');
    }
    final html = _unescape.convert(utf8.decode(resp.bodyBytes));
    final items = <SteamGameDetail>[];
    for (final m in _rowRe.allMatches(html)) {
      final head = m.group(1)!;
      final row = m.group(2)!;
      final id = _appIdRe.firstMatch(head)?.group(1);
      final title = _titleRe.firstMatch(row)?.group(1)?.trim();
      final img = _imgRe.firstMatch(row)?.group(1);
      if (id == null || title == null || title.isEmpty) continue;
      items.add(SteamGameDetail(
        appId: int.parse(id),
        name: title,
        headerImage: img ?? '',
        source: SearchSource.steam,
      ));
    }
    return items;
  }

  /// 3DM 站内搜索：中文玩家惯用名 + 现成平台字段（单机源），
  /// 覆盖 Steam 搜不到的主机独占游戏。单页全量无分页。
  /// [type]：1=单机专区，2=手游下载站（手游条目无平台字段，解析自动兼容）。
  Future<List<SteamGameDetail>> search3dm(String term, {String type = '1'}) async {
    final t = term.trim();
    if (t.isEmpty) return [];
    final uri = Uri.parse('$_threeDmBase/').replace(queryParameters: {
      'keyword': t,
      'type': type,
    });
    final resp = await _client
        .get(uri, headers: const {'User-Agent': _ua})
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) {
      throw Exception('3DM 搜索失败（HTTP ${resp.statusCode}）');
    }
    final html = _unescape.convert(utf8.decode(resp.bodyBytes));
    final items = <SteamGameDetail>[];
    for (final m in _tdBlockRe.allMatches(html)) {
      final block = m.group(1)!;
      final name = _tdName(block);
      if (name.isEmpty) continue;
      final img = _tdImgRe.firstMatch(block)?.group(1) ?? '';
      final type = _tdTypeRe.firstMatch(block)?.group(1)?.trim() ?? '';
      final platformRaw = _tdPlatformRe.firstMatch(block)?.group(1)?.trim() ?? '';
      final head = _tdHeadRe.firstMatch(block)?.group(0) ?? '';
      final detailUrl = _hrefRe.firstMatch(head)?.group(1) ?? '';
      items.add(SteamGameDetail(
        appId: 0,
        name: name,
        headerImage: img,
        platforms:
            platformRaw.isEmpty ? const [] : platformRaw.split(RegExp(r'\s+')),
        source: SearchSource.threedm,
        typeText: type,
        detailUrl: detailUrl,
      ));
    }
    return items;
  }

  /// 抓取 3DM 专区页：简介（JSON-LD description，截掉"3DM…带来"宣传尾巴）
  /// + 发售日期（"发售：<a>2011年11月11日 ( PC )</a>"首个平台）。
  /// 抓取失败不抛错，返回原条目（简介/发售日期留空）。
  Future<SteamGameDetail> threeDmDetail(SteamGameDetail base) async {
    var desc = '';
    var release = '';
    if (base.detailUrl.isNotEmpty) {
      try {
        final resp = await _client
            .get(Uri.parse(base.detailUrl), headers: const {'User-Agent': _ua})
            .timeout(const Duration(seconds: 12));
        if (resp.statusCode == 200) {
          final html = _unescape.convert(utf8.decode(resp.bodyBytes));
          desc = _tdJsonLdDescRe.firstMatch(html)?.group(1)?.trim() ?? '';
          final cut = _td3dmAdRe.firstMatch(desc);
          if (cut != null && cut.start > 10) {
            desc = desc.substring(0, cut.start).trim();
          }
          // 整段纯推广（"3DMxxx专区提供了…"句式）直接丢弃
          if (desc.startsWith('3DM') || desc.contains('专区提供')) {
            desc = '';
          }
          release = _tdReleaseRe.firstMatch(html)?.group(1)?.trim() ?? '';
        }
      } catch (_) {
        // 静默降级：专区页不可达时直接选用搜索结果条目
      }
    }
    return SteamGameDetail(
      appId: 0,
      name: base.name,
      headerImage: base.headerImage,
      releaseDateText: release,
      platforms: base.platforms,
      source: SearchSource.threedm,
      typeText: base.typeText,
      description: desc,
      detailUrl: base.detailUrl,
    );
  }

  /// 3DM 标题：class="bt" 的 a 内纯文本。
  /// em 只是关键词高亮片段（搜"如龙"时"0：誓约的场所"不在 em 里），
  /// 必须整段去标签取全文，不能只拼 em，否则丢了序号/副标题。
  String _tdName(String block) {
    final m = _tdTitleRe.firstMatch(block);
    if (m == null) return '';
    return m.group(1)!.replaceAll(RegExp(r'<[^>]+>'), '').trim();
  }

  /// 拉取 Steam 大封面 / 发售日期等详情；失败返回 null（调用方回退用搜索小图）。
  Future<SteamGameDetail?> details(int appId) async {
    final uri =
        Uri.parse('$_steamBase/api/appdetails').replace(queryParameters: {
      'appids': '$appId',
      'l': 'schinese',
      'cc': 'CN',
    });
    final resp = await _client
        .get(uri, headers: const {'User-Agent': _ua})
        .timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) return null;
    final body = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final entry = body['$appId'] as Map<String, dynamic>?;
    if (entry == null || entry['success'] != true) return null;
    final data = entry['data'] as Map<String, dynamic>?;
    if (data == null) return null;
    final platformsRaw = (data['platforms'] as Map<String, dynamic>?) ?? const {};
    final platforms = [
      if (platformsRaw['windows'] == true) 'Windows',
      if (platformsRaw['mac'] == true) 'macOS',
      if (platformsRaw['linux'] == true) 'Linux',
    ];
    final release = (data['release_date'] as Map<String, dynamic>?) ?? const {};
    return SteamGameDetail(
      appId: appId,
      name: (data['name'] as String?) ?? '',
      headerImage: (data['header_image'] as String?) ?? '',
      releaseDateText: (release['date'] as String?) ?? '',
      platforms: platforms,
      source: SearchSource.steam,
      description: (data['short_description'] as String?) ?? '',
    );
  }

  void dispose() => _client.close();
}
