import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';

/// Chat history: every past conversation, newest first.
/// Chats swiped away (hidden at once, so the list never redraws a dismissed row).
final _deleted = <String>{};

class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  Future<void> _newChat(BuildContext context, WidgetRef ref) async {
    final books = await ref.read(booksProvider.future);
    if (!context.mounted) return;
    final book = await showModalBottomSheet<Book>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Which book?', style: pixel(22)),
              const SizedBox(height: 12),
              for (final b in books)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    tileColor: bookTint(ctx, b.color),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    leading: Pix(b.cover, size: 34),
                    title: Text(b.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(b.subject),
                    onTap: () => Navigator.pop(ctx, b),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (book == null) return;
    final chat = await ref.read(repoProvider).newChat(book.id);
    ref.invalidate(chatsProvider);
    if (context.mounted) context.push('/chat/${chat.id}');
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, Chat c) async {
    final ctl = TextEditingController(text: c.title);
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Rename chat', style: pixel(20)),
        content: TextField(controller: ctl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Save')),
        ],
      ),
    );
    if (title == null || title.trim().isEmpty) return;
    await ref.read(repoProvider).renameChat(c.id, title.trim());
    ref.invalidate(chatsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final chats = ref.watch(chatsProvider);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newChat(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New chat'),
      ),
      body: DottedBackground(
        child: SafeArea(
          child: chats.when(
            loading: () => const Loading(),
            error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(chatsProvider)),
            data: (list) => RefreshIndicator(
              onRefresh: () => ref.refresh(chatsProvider.future),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 100),
                children: [
                  Text('Ask Sage', style: pixel(28, color: p.ink)),
                  Text('Questions answered from your books', style: TextStyle(color: p.inkSoft)),
                  const SizedBox(height: 18),
                  if (list.isEmpty)
                    const EmptyState(
                      sprite: 'owl',
                      title: 'No chats yet',
                      body: 'Start a chat, pick a book, and ask anything about it.',
                    ),
                  for (final c in list.where((c) => !_deleted.contains(c.id))) ...[
                    Dismissible(
                      key: ValueKey(c.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: Icon(Icons.delete_outline_rounded, color: p.danger),
                      ),
                      onDismissed: (_) async {
                        _deleted.add(c.id);
                        final container = ProviderScope.containerOf(context, listen: false);
                        try {
                          await container.read(repoProvider).deleteChat(c.id);
                        } catch (_) {
                          _deleted.remove(c.id);
                          if (context.mounted) {
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(const SnackBar(content: Text('Could not delete the chat. Try again.')));
                          }
                        }
                        container.invalidate(chatsProvider);
                      },
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          leading: SpriteTile(
                            bookSprite(c.book?['cover_emoji']),
                            size: 44,
                            color: bookTint(context, c.book?['color']),
                          ),
                          title: Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            '${c.book?['title'] ?? ''} · ${DateFormat('MMM d, h:mm a').format(c.updatedAt)}',
                            style: TextStyle(color: p.inkSoft, fontSize: 12),
                          ),
                          trailing: Icon(Icons.chevron_right_rounded, color: p.inkSoft),
                          onTap: () => context.push('/chat/${c.id}'),
                          onLongPress: () => _rename(context, ref, c),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (list.isNotEmpty)
                    Text(
                      'Long-press to rename · swipe to delete',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.inkSoft, fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
