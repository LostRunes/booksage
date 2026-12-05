import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';
import '../tour/tour.dart';

final _overview = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).dashOverview();
});
final _perBook = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).dashPerBook();
});
final _perChapter = FutureProvider.family<List<Json>, String>((ref, id) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).dashPerChapter(id);
});
final _activity = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).dashActivity();
});
final _top = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).dashTopStudents();
});
final _recent = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).dashRecent();
});

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  String? _bookId;

  Future<void> _refresh() async {
    for (final p in [_overview, _perBook, _activity, _top, _recent]) {
      ref.invalidate(p);
    }
    if (_bookId != null) ref.invalidate(_perChapter(_bookId!));
    await ref.read(_overview.future);
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final books = ref.watch(booksProvider).value ?? [];
    _bookId ??= books.firstOrNull?.id;
    final profile = ref.watch(profileProvider).value;

    return DottedBackground(
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
            children: [
              Text('Hello, ${profile?.name ?? 'Teacher'}', style: pixel(24, color: p.ink)),
              Text('What your students are curious about', style: TextStyle(color: p.inkSoft)),
              const SizedBox(height: 18),
              KeyedSubtree(key: TourKeys.dashStats, child: _async(ref.watch(_overview), (o) => _Stats(o))),
              const SizedBox(height: 22),
              TabCard(
                key: TourKeys.dashPerBook,
                label: 'Questions per book',
                sprite: 'books',
                tint: 0,
                child: _async(ref.watch(_perBook), (rows) => _BookBars(rows)),
              ),
              const SizedBox(height: 22),
              TabCard(
                label: 'Questions per chapter',
                sprite: 'bookmark',
                tint: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final b in books)
                          ChoiceChip(
                            avatar: Pix(b.cover, size: 18),
                            label: Text(b.subject),
                            selected: b.id == _bookId,
                            onSelected: (_) => setState(() => _bookId = b.id),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (_bookId != null) _async(ref.watch(_perChapter(_bookId!)), (rows) => _ChapterBars(rows)),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              TabCard(
                label: 'Last 14 days',
                sprite: 'chart',
                tint: 2,
                child: _async(ref.watch(_activity), (rows) => _ActivityLine(rows)),
              ),
              const SizedBox(height: 22),
              TabCard(
                label: 'Most curious students',
                sprite: 'medal',
                tint: 3,
                child: _async(
                  ref.watch(_top),
                  (rows) => Column(
                    children: [
                      if (rows.isEmpty) Text('No students yet', style: TextStyle(color: p.inkSoft)),
                      for (final (i, r) in rows.indexed)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: SpriteTile(avatarSprite(r['avatar_emoji']), size: 40, color: p.tint(i)),
                          title: Text(r['full_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(
                            'Loves ${r['favourite_book'] ?? '—'} · ${r['xp']} XP',
                            style: TextStyle(color: p.inkSoft, fontSize: 12),
                          ),
                          trailing: Text('${r['questions']} Qs', style: pixel(14, color: p.ink)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              TabCard(
                key: TourKeys.dashRecent,
                label: 'Recent questions',
                sprite: 'chat',
                tint: 4,
                child: _async(
                  ref.watch(_recent),
                  (rows) => Column(
                    children: [
                      if (rows.isEmpty) Text('No questions yet', style: TextStyle(color: p.inkSoft)),
                      for (final r in rows)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('"${r['question']}"', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${r['student']} · ${r['book']}${r['chapter'] == null ? '' : ' · ${r['chapter']}'}\n'
                            '${DateFormat('MMM d, h:mm a').format(DateTime.parse(r['created_at']).toLocal())}',
                            style: TextStyle(color: p.inkSoft, fontSize: 12),
                          ),
                          isThreeLine: true,
                          trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
                          onTap: () => context.push('/chat/${r['chat_id']}?ro=1'),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _async<T>(AsyncValue<T> v, Widget Function(T) data) => v.when(
  data: data,
  loading: () => const SizedBox(height: 120, child: Loading()),
  error: (e, _) => Text('$e'),
);

class _Stats extends StatelessWidget {
  const _Stats(this.o);
  final Json o;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    Widget tile(int i, String sprite, String label, Object? v) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: p.tint(i),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.ink.withValues(alpha: 0.12), width: 1.5),
        ),
        child: Column(
          children: [
            Pix(sprite, size: 26),
            Text('${v ?? '–'}', style: pixel(20, color: p.ink)),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: p.inkSoft, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        tile(0, 'question', 'questions', o['total_questions']),
        tile(1, 'backpack', 'students', o['active_students']),
        tile(2, 'chat', 'chats', o['total_chats']),
        tile(3, 'target', 'quiz acc.', o['quiz_accuracy'] == null ? null : '${o['quiz_accuracy']}%'),
      ],
    );
  }
}

class _BookBars extends StatelessWidget {
  const _BookBars(this.rows);
  final List<Json> rows;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final maxQ = rows.fold<num>(0, (m, r) => (r['questions'] as num) > m ? r['questions'] : m);
    return Column(
      children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(r['title'], style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Text(
                      '${r['questions']} Qs · ${r['students']} students',
                      style: TextStyle(color: p.inkSoft, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 14,
                    value: maxQ == 0 ? 0 : (r['questions'] as num) / maxQ,
                    backgroundColor: p.border.withValues(alpha: 0.5),
                    color: hexColor(r['color'], p.primary),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ChapterBars extends StatelessWidget {
  const _ChapterBars(this.rows);
  final List<Json> rows;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final maxY = rows.fold<double>(1, (m, r) => (r['questions'] as num) > m ? (r['questions'] as num).toDouble() : m);
    return Column(
      children: [
        SizedBox(
          height: 180,
          child: BarChart(
            BarChartData(
              maxY: maxY * 1.2,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(color: p.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (v, _) => Text('${v.toInt()}', style: TextStyle(fontSize: 10, color: p.inkSoft)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (v, _) =>
                        Text('Ch ${rows[v.toInt()]['chapter_number']}', style: pixel(11, color: p.ink)),
                  ),
                ),
              ),
              barGroups: [
                for (final (i, r) in rows.indexed)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: (r['questions'] as num).toDouble(),
                        width: 26,
                        color: p.primary,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final r in rows)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Ch ${r['chapter_number']}: ${r['chapter_title']} · ${r['students']} students',
              style: TextStyle(color: p.inkSoft, fontSize: 12),
            ),
          ),
      ],
    );
  }
}

class _ActivityLine extends StatelessWidget {
  const _ActivityLine(this.rows);
  final List<Json> rows;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: 170,
      child: LineChart(
        LineChartData(
          minY: 0,
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(color: p.border, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (v, _) => Text('${v.toInt()}', style: TextStyle(fontSize: 10, color: p.inkSoft)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 3,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i < 0 || i >= rows.length) return const SizedBox.shrink();
                  return Text(
                    DateFormat('d MMM').format(DateTime.parse(rows[i]['day'])),
                    style: TextStyle(fontSize: 10, color: p.inkSoft),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              isCurved: true,
              preventCurveOverShooting: true,
              color: p.primary,
              barWidth: 3,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(show: true, color: p.primary.withValues(alpha: 0.15)),
              spots: [for (final (i, r) in rows.indexed) FlSpot(i.toDouble(), (r['questions'] as num).toDouble())],
            ),
          ],
        ),
      ),
    );
  }
}
