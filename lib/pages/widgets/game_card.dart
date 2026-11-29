import 'package:flutter/material.dart';

import '../../../models/game_record.dart';
import 'cover_view.dart';

/// 首页封面卡片：横版封面 + 状态角标 + 游戏名/副标题。
/// 封面加载失败显示"封面失效"占位，点击进编辑页可重新匹配。
class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.record,
    this.onTap,
    this.onLongPress,
  });

  final GameRecord record;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildCover(scheme),
                  Positioned(left: 6, top: 6, child: _buildStatusBadge()),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.name.isEmpty ? '未命名' : record.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    record.metaText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(ColorScheme scheme) {
    return CoverView(
      coverPath: record.coverPath,
      coverUrl: record.coverUrl,
      emptyPlaceholder: _fallback(
        scheme,
        Icons.sports_esports_outlined,
        '未设置封面\n点击编辑添加',
      ),
      brokenPlaceholder: _fallback(
        scheme,
        Icons.image_not_supported_outlined,
        '封面失效\n点击编辑重新匹配',
      ),
    );
  }

  Widget _fallback(ColorScheme scheme, IconData icon, String text) {
    return Container(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.8),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 26, color: scheme.onSurfaceVariant),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              color: scheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge() {
    final s = record.status;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: s.color.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, size: 11, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            s.label,
            style: const TextStyle(
              fontSize: 10,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
