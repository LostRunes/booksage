import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';

class BookScreen extends ConsumerWidget {
  const BookScreen({super.key, required this.bookId});
  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final book = ref.watch(booksProvider).value?.where((b) => b.id == bookId).firstOrNull;
    final chapters = ref.watch(chaptersProvider(bookId));
    final done = ref.watch(doneTopicsProvider).value ?? {};

    return Scaffold(
      appBar: AppBar(title: Text(book?.title ?? 'Book')),
      floatingActionButton: book == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                final chat = await ref.read(repoProvider).newChat(book.id);
                ref.invalidate(chatsProvider);
                if (context.mounted) context.push('/chat/${chat.id}');
              },
              icon: const Pix('chat', size: 22),
              label: const Text('Ask about this book'),
            ),
      body: DottedBackground(
        child: chapters.when(
          loading: () => const Loading(),
          error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(chaptersProvider(bookId))),
          data: (list) {
            final all = list.expand((c) => c.topics).toList();
            final doneHere = all.where((t) => done.contains(t.id)).length;
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
              children: [
                if (book != null) _Header(book: book, done: doneHere, total: all.length),
                const SizedBox(height: 20),
                for (final (i, ch) in list.indexed) ...[
                  TabCard(
                    label: 'Chapter ${ch.number}',
                    sprite: const ['leaf', 'sprout', 'blossom', 'clover'][i % 4],
                    tint: i,
                    padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(ch.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        ),
                        if (ch.summary.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                            child: Text(ch.summary, style: TextStyle(color: p.inkSoft, fontSize: 13)),
                          ),
                        for (final t in ch.topics) _TopicRow(topic: t, done: done.contains(t.id)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.book, required this.done, required this.total});
  final Book book;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bookTint(context, book.color),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.ink.withValues(alpha: 0.15), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pix(book.cover, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.subject.toUpperCase(), style: pixel(12, color: p.inkSoft)),
                    Text(book.publisher, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(book.license, style: TextStyle(color: p.inkSoft, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PixelBar(value: total == 0 ? 0 : done / total, color: p.primary),
              ),
              const SizedBox(width: 10),
              Text('$done/$total topics', style: pixel(12, color: p.ink)),
            ],
          ),
        ],
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.topic, required this.done});
  final Topic topic;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return ListTile(
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Container(
        width: 40,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: done ? p.secondary.withValues(alpha: 0.5) : p.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.border),
        ),
        child: done
            ? Icon(Icons.check_rounded, size: 18, color: p.ink)
            : Text(topic.number, style: pixel(12, color: p.ink)),
      ),
      title: Text(topic.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
      subtitle: Text('${topic.minutes} min read', style: TextStyle(color: p.inkSoft, fontSize: 12)),
      trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
      onTap: () => context.push('/topic/${topic.id}'),
    );
  }
}
