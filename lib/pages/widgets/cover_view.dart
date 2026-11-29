import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../services/cover_store.dart';
import '../../../services/steam_api.dart';

/// 统一封面渲染：本地文件 > 网络URL > 占位。
/// 本地图用 existsSync 检查（文件被清理时自动回退网络图/占位）。
class CoverView extends StatelessWidget {
  const CoverView({
    super.key,
    required this.coverPath,
    required this.coverUrl,
    this.fit = BoxFit.cover,
    this.emptyPlaceholder,
    this.brokenPlaceholder,
  });

  final String coverPath;
  final String coverUrl;
  final BoxFit fit;

  /// 无任何封面数据时的占位（必传，各场景文案不同）
  final Widget? emptyPlaceholder;

  /// 网络图加载失败时的占位
  final Widget? brokenPlaceholder;

  @override
  Widget build(BuildContext context) {
    if (coverPath.isNotEmpty && CoverStore.file(coverPath).existsSync()) {
      return Image.file(
        CoverStore.file(coverPath),
        fit: fit,
      );
    }
    if (coverUrl.isNotEmpty) {
      final scheme = Theme.of(context).colorScheme;
      return CachedNetworkImage(
        imageUrl: coverUrl,
        fit: fit,
        httpHeaders: SteamApi.imageHeaders,
        fadeInDuration: const Duration(milliseconds: 150),
        placeholder: (_, _) =>
            ColoredBox(color: scheme.surfaceContainerHighest),
        errorWidget: (_, _, _) =>
            brokenPlaceholder ?? emptyPlaceholder ?? const SizedBox.expand(),
      );
    }
    return emptyPlaceholder ?? const SizedBox.expand();
  }
}
