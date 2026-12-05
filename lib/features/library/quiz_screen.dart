import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key, required this.topicId});
  final String topicId;
  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  int _i = 0;
  int _score = 0;
  String? _picked; // chosen option, or 'revealed' for short answers
  final _short = TextEditingController();

  Future<void> _answer(Question q, String given, bool correct) async {
    setState(() {
      _picked = given;
      if (correct) _score++;
    });
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(repoProvider);
    // XP only for the first right answer to a question, so "Try again" can't farm it.
    final paid = correct && await repo.answeredRightBefore(q.id);
    await repo.recordAttempt(q, given, correct);
    if (correct && !paid) await repo.awardXp(10);
    // Keep Home's XP and accuracy current even if the quiz is left with the back arrow.
    container.invalidate(profileProvider);
    container.invalidate(quizStatsProvider);
  }

  void _next() => setState(() {
    _i++;
    _picked = null;
    _short.clear();
  });

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final qs = ref.watch(questionsProvider(widget.topicId));
    return Scaffold(
      appBar: AppBar(title: const Text('Practice quest')),
      body: DottedBackground(
        child: qs.when(
          loading: () => const Loading(),
          error: (e, _) => ErrorView(e),
          data: (list) {
            if (list.isEmpty) return const EmptyState(sprite: 'envelope', title: 'No questions yet');
            if (_i >= list.length) return _results(p, list.length);
            final q = list[_i];
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    Text('Q${_i + 1}/${list.length}', style: pixel(16, color: p.ink)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PixelBar(value: _i / list.length, segments: list.length, color: p.primary),
                    ),
                    const SizedBox(width: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Pix('star', size: 20),
                        const SizedBox(width: 4),
                        Text('$_score', style: pixel(16, color: p.ink)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TabCard(
                  label: switch (q.kind) {
                    'mcq' => 'Pick one',
                    'true_false' => 'True or false',
                    _ => 'In your words',
                  },
                  sprite: const ['sprout', 'clover', 'tree'][q.difficulty - 1],
                  tint: _i,
                  child: Text(q.prompt, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.4)),
                ),
                const SizedBox(height: 18),
                if (q.kind == 'short') ..._shortAnswer(p, q) else ..._options(p, q),
                if (_picked != null) ...[
                  const SizedBox(height: 16),
                  if (q.explanation.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: p.tint(1), borderRadius: BorderRadius.circular(16)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Pix('bulb', size: 22),
                          const SizedBox(width: 8),
                          Expanded(child: Text(q.explanation, style: const TextStyle(height: 1.4))),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _next, child: Text(_i == list.length - 1 ? 'See results' : 'Next')),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _options(AppPalette p, Question q) => [
    for (final o in q.options)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: _picked == null
              ? p.paper
              : o == q.answer
              ? p.success.withValues(alpha: 0.3)
              : o == _picked
              ? p.danger.withValues(alpha: 0.25)
              : p.paper,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: p.border, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _picked != null ? null : () => _answer(q, o, o == q.answer),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(o, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                  if (_picked != null && o == q.answer) const Pix('check', size: 22),
                  if (_picked == o && o != q.answer) const Pix('cross', size: 22),
                ],
              ),
            ),
          ),
        ),
      ),
  ];

  List<Widget> _shortAnswer(AppPalette p, Question q) => [
    TextField(
      controller: _short,
      minLines: 2,
      maxLines: 5,
      enabled: _picked == null,
      decoration: const InputDecoration(hintText: 'Type your answer…'),
    ),
    const SizedBox(height: 12),
    if (_picked == null)
      FilledButton(onPressed: () => setState(() => _picked = 'revealed'), child: const Text('Check answer'))
    else ...[
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: p.tint(0), borderRadius: BorderRadius.circular(16)),
        child: Text('Model answer: ${q.answer}', style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
      ),
      if (_picked == 'revealed') ...[
        const SizedBox(height: 12),
        Text(
          'Did you get it?',
          textAlign: TextAlign.center,
          style: pixel(15, color: p.ink),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(onPressed: () => _answer(q, _short.text, false), child: const Text('Not yet')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(onPressed: () => _answer(q, _short.text, true), child: const Text('Got it!')),
            ),
          ],
        ),
      ],
    ],
  ];

  Widget _results(AppPalette p, int total) {
    final ratio = _score / total;
    return EmptyState(
      sprite: ratio >= .8 ? 'trophy' : (ratio >= .5 ? 'star' : 'sprout'),
      title: 'You scored $_score/$total',
      body: '+${_score * 10} XP earned. ${ratio >= .8 ? 'Amazing work!' : 'Every try makes you stronger.'}',
      action: Column(
        children: [
          FilledButton(
            onPressed: () {
              ref.invalidate(profileProvider);
              ref.invalidate(quizStatsProvider);
              Navigator.pop(context);
            },
            child: const Text('Back to topic'),
          ),
          TextButton(
            onPressed: () => setState(() {
              _i = 0;
              _score = 0;
              _picked = null;
            }),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
