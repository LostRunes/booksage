import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../core/theme/theme_controller.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';
import '../tour/tour.dart';

const _cheers = [
  ('You are capable of amazing things!', 'blossom'),
  ('Small steps every day.', 'sprout'),
  ('I got this.', 'heart'),
  ('Progress, not perfection.', 'clover'),
  ('Curiosity is a superpower.', 'star'),
];

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(profileProvider);
    ref.invalidate(tasksProvider);
    ref.invalidate(continueProvider);
    ref.invalidate(quizStatsProvider);
    ref.invalidate(doneTopicsProvider);
    await ref.read(profileProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final profile = ref.watch(profileProvider).value;
    final cheer = _cheers[DateTime.now().day % _cheers.length];
    final hour = DateTime.now().hour;
    final hello = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');

    return DottedBackground(
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$hello,',
                          style: TextStyle(color: p.inkSoft, fontWeight: FontWeight.w600),
                        ),
                        Text('${profile?.firstName ?? 'friend'}!', style: pixel(28, color: p.ink)),
                        Text('Plan today. Level up tomorrow.', style: TextStyle(color: p.inkSoft, fontSize: 13)),
                      ],
                    ),
                  ),
                  SpriteTile(profile?.avatar ?? 'sprout', size: 58, color: p.tint(2)),
                ],
              ),
              const SizedBox(height: 20),
              if (profile != null)
                KeyedSubtree(
                  key: TourKeys.playerCard,
                  child: _PlayerCard(profile: profile),
                ),
              const SizedBox(height: 22),
              KeyedSubtree(key: TourKeys.questLog, child: const _QuestLog()),
              const SizedBox(height: 22),
              KeyedSubtree(key: TourKeys.continueReading, child: const _ContinueReading()),
              const SizedBox(height: 22),
              Center(
                child: Sticker(text: cheer.$1, sprite: cheer.$2, tint: 4, angle: -0.025),
              ),
              const SizedBox(height: 22),
              KeyedSubtree(
                key: TourKeys.quickAccess,
                child: TabCard(
                  label: 'Quick access',
                  sprite: 'leaf',
                  tint: 1,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _Quick('books', 'Library', () => onOpenTab(1)),
                      _Quick('chat', 'Ask Sage', () => onOpenTab(2)),
                      _Quick('target', 'Practice', () => onOpenTab(1)),
                      _Quick('palette', 'Themes', () => onOpenTab(3)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _BookShelf(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "Daily Quest" footer bar: streak, level/XP and accuracy.
class _PlayerCard extends ConsumerWidget {
  const _PlayerCard({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final stats = ref.watch(quizStatsProvider).value;
    final done = ref.watch(doneTopicsProvider).value?.length ?? 0;
    final acc = (stats == null || stats.attempts == 0) ? '–' : '${(100 * stats.correct / stats.attempts).round()}%';

    Widget stat(String sprite, String label, String value) => Expanded(
      child: Column(
        children: [
          Pix(sprite, size: 26),
          const SizedBox(height: 2),
          Text(value, style: pixel(17, color: p.ink)),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: p.inkSoft, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.tint(0),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.ink.withValues(alpha: 0.18), width: 2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text('LV ${profile.level}', style: pixel(16, color: p.ink)),
              const SizedBox(width: 10),
              Expanded(
                child: PixelBar(value: profile.levelProgress, color: p.primary),
              ),
              const SizedBox(width: 10),
              Text('${profile.xp % 100}/100 XP', style: pixel(12, color: p.inkSoft)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              stat('fire', 'day streak', '${profile.streak}'),
              stat('star', 'total XP', '${profile.xp}'),
              stat('book', 'topics done', '$done'),
              stat('target', 'quiz accuracy', acc),
            ],
          ),
        ],
      ),
    );
  }
}

/// Quests being saved right now (a second tap is ignored until the first finishes).
final _busyTasks = <String>{};

/// Quests swiped away (hidden at once, so the list never redraws a dismissed row).
final _deletedTasks = <String>{};

class _QuestLog extends ConsumerWidget {
  const _QuestLog();

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final c = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('New quest', style: pixel(20)),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Read 4.2 and do the quiz'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Add')),
        ],
      ),
    );
    if (title == null || title.trim().isEmpty) return;
    await ref.read(repoProvider).addTask(title);
    ref.invalidate(tasksProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final tasks = ref.watch(tasksProvider);
    final list = tasks.value ?? [];
    final doneCount = list.where((t) => t.done).length;
    return TabCard(
      label: "Today's quests",
      sprite: 'scroll',
      tint: 0,
      footer: 'focus · progress · victory',
      trailing: Pill(list.isEmpty ? 'add one' : '$doneCount/${list.length} done', tint: 1),
      child: Column(
        children: [
          if (tasks.isLoading && list.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Loading()),
          if (!tasks.isLoading && list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('No quests yet. What will you conquer today?', style: TextStyle(color: p.inkSoft)),
            ),
          for (final t in list.where((t) => !_deletedTasks.contains(t.id)))
            Dismissible(
              key: ValueKey(t.id),
              direction: DismissDirection.endToStart,
              onDismissed: (_) async {
                _deletedTasks.add(t.id);
                final container = ProviderScope.containerOf(context, listen: false);
                try {
                  await container.read(repoProvider).deleteTask(t.id);
                } catch (_) {
                  _deletedTasks.remove(t.id);
                }
                container.invalidate(tasksProvider);
              },
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 12),
                child: Icon(Icons.delete_outline, color: p.danger),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  if (!_busyTasks.add(t.id)) return; // ignore a double tap while saving
                  // Taken before any await: still valid if Home goes away meanwhile (e.g. sign-out).
                  final container = ProviderScope.containerOf(context, listen: false);
                  final repo = container.read(repoProvider);
                  final prefs = container.read(prefsProvider);
                  try {
                    await repo.toggleTask(t);
                    // +5 XP the first time a quest is ticked; unticking and ticking again pays nothing.
                    final key = 'quest_xp_${t.id}';
                    if (!t.done && !(prefs.getBool(key) ?? false)) {
                      await repo.awardXp(5);
                      await prefs.setBool(key, true); // only once the XP was really awarded
                    }
                  } catch (_) {
                    // offline or failed: the list below reloads and shows the real state
                  } finally {
                    _busyTasks.remove(t.id);
                  }
                  container.invalidate(tasksProvider);
                  container.invalidate(profileProvider);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      _PixelCheck(checked: t.done),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          t.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: t.done ? p.inkSoft : p.ink,
                            decoration: t.done ? TextDecoration.lineThrough : null,
                          ),
                        ),
                      ),
                      if (t.done) Text('+5 XP', style: pixel(11, color: p.success)),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _add(context, ref),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add a quest'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PixelCheck extends StatelessWidget {
  const _PixelCheck({required this.checked});
  final bool checked;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: checked ? p.secondary : Colors.transparent,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: p.ink.withValues(alpha: 0.6), width: 2),
      ),
      child: checked ? Icon(Icons.check_rounded, size: 16, color: p.ink) : null,
    );
  }
}

class _ContinueReading extends ConsumerWidget {
  const _ContinueReading();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final row = ref.watch(continueProvider).value;
    final topic = row?['topics'];
    if (topic == null) return const SizedBox.shrink();
    final book = topic['books'] ?? {};
    return TabCard(
      label: 'Continue reading',
      sprite: 'bookmark',
      tint: 3,
      child: InkWell(
        onTap: () => context.push('/topic/${topic['id']}'),
        child: Row(
          children: [
            SpriteTile(bookSprite(book['cover_emoji']), color: bookTint(context, book['color'])),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${topic['number']} · ${topic['title']}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  Text('${book['title']} · ${topic['est_minutes']} min', style: TextStyle(color: p.inkSoft)),
                ],
              ),
            ),
            Icon(Icons.play_circle_fill_rounded, size: 34, color: p.primary),
          ],
        ),
      ),
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick(this.sprite, this.label, this.onTap);
  final String sprite;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          children: [
            SpriteTile(sprite, size: 52, color: p.tint(label.length)),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _BookShelf extends ConsumerWidget {
  const _BookShelf();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final books = ref.watch(booksProvider).value ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('YOUR BOOKSHELF', style: pixel(14, color: p.inkSoft)),
        const SizedBox(height: 10),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: books.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final b = books[i];
              return InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => context.push('/book/${b.id}'),
                child: Container(
                  width: 150,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: bookTint(context, b.color),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.ink.withValues(alpha: 0.15), width: 1.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Pix(b.cover, size: 40),
                      const Spacer(),
                      Text(b.subject.toUpperCase(), style: pixel(11, color: p.inkSoft)),
                      Text(b.title, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
