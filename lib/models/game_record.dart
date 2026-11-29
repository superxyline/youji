import 'package:flutter/material.dart';

/// 游玩状态：想玩 / 正在玩 / 已通关 / 已弃坑
enum GameStatus {
  wishlist,
  playing,
  completed,
  abandoned;

  static GameStatus tryParse(String raw) {
    for (final s in GameStatus.values) {
      if (s.name == raw) return s;
    }
    return GameStatus.playing;
  }

  String get label => switch (this) {
        GameStatus.wishlist => '想玩',
        GameStatus.playing => '正在玩',
        GameStatus.completed => '已通关',
        GameStatus.abandoned => '已弃坑',
      };

  Color get color => switch (this) {
        GameStatus.wishlist => const Color(0xFFFF9800),
        GameStatus.playing => const Color(0xFF2196F3),
        GameStatus.completed => const Color(0xFF4CAF50),
        GameStatus.abandoned => const Color(0xFF9E9E9E),
      };

  IconData get icon => switch (this) {
        GameStatus.wishlist => Icons.bookmark_border,
        GameStatus.playing => Icons.play_circle_outline,
        GameStatus.completed => Icons.check_circle,
        GameStatus.abandoned => Icons.do_not_disturb_on_outlined,
      };
}

/// 一条游戏记录。封面只存 URL（失效后可在编辑页重新搜索匹配）。
class GameRecord {
  GameRecord({
    required this.id,
    required this.name,
    this.coverUrl = '',
    this.coverPath = '',
    this.status = GameStatus.playing,
    this.clearDate,
    this.startDate,
    this.platform = '',
    this.note = '',
    this.description = '',
    this.rating = 0,
    this.platinum = false,
    this.steamAppId,
    this.releaseDateText = '',
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name;

  /// 网络封面 URL（Steam/3DM）
  String coverUrl;

  /// 本地封面文件名（相册选图拷贝进应用私有目录），显示优先级高于 coverUrl。
  String coverPath;
  GameStatus status;
  DateTime? clearDate;

  /// 开始游玩日期：与通关日期配合算出历时天数。
  DateTime? startDate;
  String platform;
  String note;

  /// 游戏简介：Steam=short_description；3DM=专区页 JSON-LD 介绍。可手动改。
  String description;

  /// 个人评分 0~5（0=未评分）。
  int rating;

  /// 白金/100% 达成（仅"已通关"状态有意义）。
  bool platinum;
  int? steamAppId;
  String releaseDateText;
  final DateTime createdAt;
  DateTime updatedAt;

  String get clearDateText {
    final d = clearDate;
    if (d == null) return '';
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String get startDateText {
    final d = startDate;
    if (d == null) return '';
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  /// 历时天数（开始→通关），缺一不可。
  int? get playDays {
    final s = startDate;
    final c = clearDate;
    if (s == null || c == null) return null;
    final d = c.difference(s).inDays;
    return d < 0 ? null : d;
  }

  /// 卡片副标题：通关日期 / 状态副文案 + 历时 + 白金 + 平台
  String get metaText {
    final parts = <String>[
      switch (status) {
        GameStatus.completed =>
          clearDateText.isEmpty ? '通关时间未填' : clearDateText,
        GameStatus.playing => '游玩中',
        GameStatus.wishlist => '计划中',
        GameStatus.abandoned => '已搁置',
      },
    ];
    final days = playDays;
    if (days != null) parts.add('历时 $days 天');
    if (platinum && status == GameStatus.completed) parts.add('白金');
    final p = platform.trim();
    if (p.isNotEmpty) parts.add(p);
    return parts.join(' · ');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'coverUrl': coverUrl,
        'coverPath': coverPath,
        'status': status.name,
        'clearDate': clearDate?.toIso8601String(),
        'startDate': startDate?.toIso8601String(),
        'platform': platform,
        'note': note,
        'description': description,
        'rating': rating,
        'platinum': platinum,
        'steamAppId': steamAppId,
        'releaseDateText': releaseDateText,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory GameRecord.fromJson(Map<String, dynamic> json) => GameRecord(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        coverUrl: (json['coverUrl'] as String?) ?? '',
        coverPath: (json['coverPath'] as String?) ?? '',
        status: GameStatus.tryParse((json['status'] as String?) ?? ''),
        clearDate: json['clearDate'] == null
            ? null
            : DateTime.tryParse(json['clearDate'] as String),
        startDate: json['startDate'] == null
            ? null
            : DateTime.tryParse(json['startDate'] as String),
        platform: (json['platform'] as String?) ?? '',
        note: (json['note'] as String?) ?? '',
        description: (json['description'] as String?) ?? '',
        rating: (json['rating'] as num?)?.toInt() ?? 0,
        platinum: (json['platinum'] as bool?) ?? false,
        steamAppId: json['steamAppId'] as int?,
        releaseDateText: (json['releaseDateText'] as String?) ?? '',
        createdAt:
            DateTime.tryParse((json['createdAt'] as String?) ?? '') ?? DateTime.now(),
        updatedAt:
            DateTime.tryParse((json['updatedAt'] as String?) ?? '') ?? DateTime.now(),
      );
}
