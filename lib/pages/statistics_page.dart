import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/library_controller.dart';
import '../../models/game_record.dart';

/// 统计与时间线页：Tab1 年度统计（通关数/白金/状态分布/平台分布/平均历时），
/// Tab2 按通关日期分组的时间线。
class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('统计与时间线'),
          bottom: const TabBar(
            tabs: [Tab(text: '统计'), Tab(text: '时间线')],
          ),
        ),
        body: const TabBarView(children: [_StatsTab(), _TimelineTab()]),
      ),
    );
  }
}

class _StatsTab extends StatefulWidget {
  const _StatsTab();

  @override
  State<_StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<_StatsTab> {
  int? _year; // null = 全部

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lib = Get.find<LibraryController>();
    return Obx(() {
      final all = lib.records;
      final completed =
          all.where((e) => e.status == GameStatus.completed).toList();
      final years = (completed
              .where((e) => e.clearDate != null)
              .map((e) => e.clearDate!.year)
              .toSet()
              .toList())
        ..sort();
      final done = (_year == null)
          ? completed
          : completed
              .where((e) => e.clearDate != null && e.clearDate!.year == _year)
              .toList();
      final platinum = done.where((e) => e.platinum).length;
      final dayList = [
        for (final e in done)
          if (e.playDays != null) e.playDays!,
      ];
      final avgDays = dayList.isEmpty
          ? null
          : (dayList.reduce((a, b) => a + b) / dayList.length).round();

      // 平台分布 Top5（用户自填的平台名直接分组）
      final platCount = <String, int>{};
      for (final e in all) {
        final p = e.platform.trim();
        if (p.isNotEmpty) {
          platCount[p] = (platCount[p] ?? 0) + 1;
        }
      }
      final platList = platCount.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final platTop = platList.take(5).toList();

      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // 年份筛选
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('全部'),
                selected: _year == null,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _year = null),
              ),
              for (final y in years.reversed)
                ChoiceChip(
                  label: Text('$y 年'),
                  selected: _year == y,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _year = y),
                ),
            ],
          ),
          const SizedBox(height: 16),
          // 核心数字
          Row(
            children: [
              Expanded(
                child: _bigCard(
                  scheme,
                  '${done.length}',
                  '通关款数',
                  Icons.check_circle_outline,
                  const Color(0xFF4CAF50),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _bigCard(
                  scheme,
                  '$platinum',
                  '白金 / 100%',
                  Icons.emoji_events_outlined,
                  Colors.amber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (avgDays != null)
            _bigCard(
              scheme,
              '$avgDays 天',
              '平均通关历时（开始→通关，${dayList.length} 款有记录）',
              Icons.timelapse,
              scheme.primary,
            ),
          const SizedBox(height: 16),
          _panel(
            scheme,
            title: '状态分布（共 ${all.length} 条记录）',
            child: Column(
              children: [
                for (final s in GameStatus.values)
                  _bar(
                    scheme,
                    s.label,
                    s.color,
                    all.where((e) => e.status == s).length,
                    all.length,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (platTop.isNotEmpty)
            _panel(
              scheme,
              title: '平台分布 Top ${platTop.length}',
              child: Column(
                children: [
                  for (final e in platTop)
                    _bar(
                      scheme,
                      e.key,
                      scheme.primary,
                      e.value,
                      all.length,
                    ),
                ],
              ),
            ),
        ],
      );
    });
  }

  Widget _bigCard(
    ColorScheme scheme,
    String value,
    String label,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 28, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel(
    ColorScheme scheme, {
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _bar(
    ColorScheme scheme,
    String label,
    Color color,
    int count,
    int total,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : count / total,
                minHeight: 10,
                backgroundColor: scheme.surfaceContainerHighest,
                color: color,
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(
              '$count',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineTab extends StatelessWidget {
  const _TimelineTab();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lib = Get.find<LibraryController>();
    return Obx(() {
      final done =
          lib.records
              .where(
                (e) =>
                    e.status == GameStatus.completed && e.clearDate != null,
              )
              .toList()
            ..sort((a, b) => b.clearDate!.compareTo(a.clearDate!));
      if (done.isEmpty) {
        return Center(
          child: Text(
            '还没有带通关日期的记录',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        );
      }
      // 按年-月分组
      final groups = <String, List<GameRecord>>{};
      for (final r in done) {
        final d = r.clearDate!;
        final key = '${d.year}-${d.month.toString().padLeft(2, '0')}';
        (groups[key] ??= []).add(r);
      }
      final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        itemCount: keys.length,
        itemBuilder: (context, i) {
          final key = keys[i];
          final list = groups[key]!;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  '${key.split('-')[0]} 年 ${int.parse(key.split('-')[1])} 月 · ${list.length} 款',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ),
              for (final r in list)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Text(
                    '${r.clearDate!.month}/${r.clearDate!.day}',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (r.platinum)
                        const Icon(Icons.emoji_events,
                            size: 14, color: Colors.amber),
                      if (r.rating > 0) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.star_rounded,
                            size: 14, color: Colors.amber),
                        const SizedBox(width: 2),
                        Text('${r.rating}',
                            style: const TextStyle(fontSize: 11)),
                      ],
                    ],
                  ),
                  subtitle: r.platform.trim().isEmpty
                      ? null
                      : Text(r.platform.trim(),
                          style: const TextStyle(fontSize: 11)),
                ),
              if (i != keys.length - 1) const Divider(height: 8),
            ],
          );
        },
      );
    });
  }
}
