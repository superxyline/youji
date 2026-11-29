import 'dart:convert';

import 'package:http/http.dart' as http;

/// 快懂百科（baike.com，原头条百科）简介抓取。
/// 为什么不是百度百科：PC/m 站词条直拼均 403（TLS 层反爬，无法低成本绕过），
/// 而快懂百科词条直拼可用、meta description 为纯官方介绍无平台推广，
/// 实测质量优于 3DM 专区页 JSON-LD（含"3DM将会带来…"推广尾巴）。
class BaikeApi {
  BaikeApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/124.0 Safari/537.36';
  static final RegExp _descRe =
      RegExp(r'<meta name="description" content="([^"]+)"');
  static final RegExp _titleRe = RegExp(r'<title>([^<]+)</title>');

  /// 按词条名抓简介；词条不存在/被拦/描述过短返回 ''（调用方回退默认简介）。
  Future<String> description(String term) async {
    final t = term.trim();
    if (t.isEmpty) return '';
    final uri = Uri.parse(
        'https://www.baike.com/wiki/${Uri.encodeComponent(t)}');
    try {
      final resp = await _client
          .get(uri, headers: const {'User-Agent': _ua})
          .timeout(const Duration(seconds: 12));
      if (resp.statusCode != 200) return '';
      final html = utf8.decode(resp.bodyBytes);
      // title 校验：词条页形如 "词条名-快懂百科"，防 404/搜索页误配
      final title = _titleRe.firstMatch(html)?.group(1) ?? '';
      if (!title.contains('快懂百科')) return '';
      final desc = _descRe.firstMatch(html)?.group(1)?.trim() ?? '';
      return desc.length < 20 ? '' : desc;
    } catch (_) {
      return '';
    }
  }

  void dispose() => _client.close();
}
