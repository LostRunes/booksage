import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';

class TopicScreen extends ConsumerStatefulWidget {
  const TopicScreen({super.key, required this.topicId});
  final String topicId;
  @override
  ConsumerState<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends ConsumerState<TopicScreen> {
  double _fontSize = 17;

  @override
  void initState() {
    super.initState();
    // Opening a topic marks it "reading" (unless already done) for Continue Reading.
    Future.microtask(() async {
      if (!mounted) return;
      final container = ProviderScope.containerOf(context, listen: false);
      await container.read(repoProvider).markReading(widget.topicId);
      container.invalidate(continueProvider);
    });
  }

  bool _finishing = false;

  Future<void> _finish() async {
    if (_finishing) return; // a double tap must not pay twice
    _finishing = true;
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(repoProvider);
    final bool already;
    try {
      already = await repo.topicStatus(widget.topicId) == 'done';
      await repo.markTopic(widget.topicId, 'done');
      if (!already) await repo.awardXp(20);
    } finally {
      _finishing = false;
    }
    container.invalidate(doneTopicsProvider);
    container.invalidate(continueProvider);
    container.invalidate(profileProvider);
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(already ? 'Already finished' : 'Topic complete! +20 XP')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final topic = ref.watch(topicProvider(widget.topicId));
    final done = ref.watch(doneTopicsProvider).value?.contains(widget.topicId) ?? false;

    return topic.when(
      loading: () => const Scaffold(body: Loading()),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(e)),
      data: (t) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: Text(t.number),
            actions: [
              IconButton(
                tooltip: 'Smaller text',
                onPressed: () => setState(() => _fontSize = (_fontSize - 1).clamp(13, 26)),
                icon: const Icon(Icons.text_decrease_rounded),
              ),
              IconButton(
                tooltip: 'Bigger text',
                onPressed: () => setState(() => _fontSize = (_fontSize + 1).clamp(13, 26)),
                icon: const Icon(Icons.text_increase_rounded),
              ),
            ],
            bottom: TabBar(
              labelStyle: pixel(14),
              indicatorColor: p.primary,
              labelColor: p.ink,
              unselectedLabelColor: p.inkSoft,
              tabs: const [
                Tab(text: 'READ'),
                Tab(text: 'KEY TERMS'),
                Tab(text: 'PRACTICE'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _ReadTab(topic: t, fontSize: _fontSize, done: done, onFinish: _finish),
              _TermsTab(topic: t),
              _PracticeTab(topic: t),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReadTab extends StatelessWidget {
  const _ReadTab({required this.topic, required this.fontSize, required this.done, required this.onFinish});
  final Topic topic;
  final double fontSize;
  final bool done;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final paras = topic.content.split(RegExp(r'\n\s*\n')).where((s) => s.trim().isNotEmpty);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
      children: [
        Text(topic.title, style: pixel(24, color: p.ink)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            Pill('${topic.minutes} min', tint: 1, sprite: 'clock'),
            if (done) Pill('finished', tint: 0, sprite: 'check'),
          ],
        ),
        if (topic.objectives.isNotEmpty) ...[
          const SizedBox(height: 18),
          TabCard(
            label: 'By the end you can',
            sprite: 'target',
            tint: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final o in topic.objectives)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text('•  $o', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        for (final para in paras)
          para.startsWith('[Figure')
              ? Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.tint(1).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Pix('picture', size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          para.replaceAll(RegExp(r'^\[Figure:?\s*|\]$'), ''),
                          style: TextStyle(fontSize: fontSize - 3, color: p.inkSoft, fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SelectableText(
                    para.trim(),
                    style: TextStyle(fontSize: fontSize, height: 1.6, color: p.ink),
                  ),
                ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: onFinish,
          icon: done ? const Icon(Icons.check_rounded) : const Pix('star', size: 20),
          label: Text(done ? 'Finished' : 'Mark as finished  (+20 XP)'),
        ),
        const SizedBox(height: 12),
        Text(
          'Source: OpenStax, CC BY 4.0${topic.sourceUrl == null ? '' : ' · ${topic.sourceUrl}'}',
          style: TextStyle(fontSize: 11, color: p.inkSoft),
        ),
      ],
    );
  }
}

class _TermsTab extends StatelessWidget {
  const _TermsTab({required this.topic});
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final terms = topic.keyTerms;
    if (terms.isEmpty) return const EmptyState(sprite: 'envelope', title: 'No key terms here');
    return ListView.separated(
      padding: const EdgeInsets.all(18),
      itemCount: terms.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p.tint(i),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.ink.withValues(alpha: 0.12), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(terms[i].term, style: pixel(17, color: p.ink)),
            const SizedBox(height: 4),
            Text(terms[i].definition, style: TextStyle(color: p.ink, height: 1.4)),
          ],
        ),
      ),
    );
  }
}

class _PracticeTab extends ConsumerWidget {
  const _PracticeTab({required this.topic});
  final Topic topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(questionsProvider(topic.id)).value?.length;
    return EmptyState(
      sprite: 'target',
      title: 'Practice quest',
      body: '${n ?? '…'} questions on "${topic.title}".\n+10 XP for every correct answer.',
      action: Column(
        children: [
          FilledButton(onPressed: () => context.push('/quiz/${topic.id}'), child: const Text('Start quiz')),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final chat = await ref.read(repoProvider).newChat(topic.bookId);
              ref.invalidate(chatsProvider);
              if (context.mounted) context.push('/chat/${chat.id}');
            },
            icon: const Pix('chat', size: 20),
            label: const Text('Ask Sage about this'),
          ),
        ],
      ),
    );
  }
}
