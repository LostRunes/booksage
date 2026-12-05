import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';

const _starters = {
  'Science': [
    'What does the cell membrane do?',
    'How is a prokaryotic cell different from a eukaryotic cell?',
    'What is ATP?',
  ],
  'History': [
    'Why did colonists protest the Stamp Act?',
    'What happened at the Battle of Saratoga?',
    'What were the Articles of Confederation?',
  ],
  'Civics': ['What is federalism?', 'What does the First Amendment protect?', 'Why was the Bill of Rights added?'],
};

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.chatId, this.readOnly = false});
  final String chatId;
  final bool readOnly;
  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _thinking = false;
  String? _pending; // the question shown while waiting

  Future<void> _send(Chat chat, List<Message> history, [String? text]) async {
    final q = (text ?? _input.text).trim();
    if (q.isEmpty || _thinking) return;
    _input.clear();
    setState(() {
      _thinking = true;
      _pending = q;
    });
    _toBottom();
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await ref.read(repoProvider).ask(chat, q, history);
      container.invalidate(messagesProvider(widget.chatId));
      container.invalidate(chatProvider(widget.chatId));
      container.invalidate(chatsProvider);
      if (mounted) await ref.read(messagesProvider(widget.chatId).future);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not send: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _thinking = false;
          _pending = null;
        });
      }
      _toBottom();
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 200,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  });

  void _showSource(Source s) {
    final p = AppPalette.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .55,
        builder: (_, sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.all(22),
          children: [
            Pill(s.label, tint: 1),
            const SizedBox(height: 10),
            Text(s.topicTitle, style: pixel(20, color: p.ink)),
            Text(s.chapterTitle, style: TextStyle(color: p.inkSoft)),
            const SizedBox(height: 14),
            Text(s.content, style: const TextStyle(fontSize: 16, height: 1.6)),
            const SizedBox(height: 18),
            if (s.topicId != null)
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.push('/topic/${s.topicId}');
                },
                child: const Text('Open this topic'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final chat = ref.watch(chatProvider(widget.chatId));
    final msgs = ref.watch(messagesProvider(widget.chatId));

    return chat.when(
      loading: () => const Scaffold(body: Loading()),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(e)),
      data: (c) {
        final list = msgs.value ?? [];
        final subject = ref.watch(booksProvider).value?.where((b) => b.id == c.bookId).firstOrNull?.subject;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                SpriteTile(bookSprite(c.book?['cover_emoji']), size: 36, color: bookTint(context, c.book?['color'])),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: pixel(17, color: p.ink),
                      ),
                      Text(c.book?['title'] ?? '', style: TextStyle(fontSize: 12, color: p.inkSoft)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          body: DottedBackground(
            child: Column(
              children: [
                Expanded(
                  child: msgs.isLoading && list.isEmpty
                      ? const Loading()
                      : ListView(
                          controller: _scroll,
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          children: [
                            if (list.isEmpty && _pending == null) _intro(p, c, list, subject),
                            for (final m in list) _Bubble(message: m, onSource: _showSource),
                            if (_pending != null) _Bubble(message: Message({'role': 'user', 'content': _pending})),
                            if (_thinking)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Pix('owl', size: 22),
                                      const SizedBox(width: 8),
                                      Text('Sage is flipping pages…', style: pixel(13, color: p.inkSoft)),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
                if (!widget.readOnly)
                  SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      decoration: BoxDecoration(
                        color: p.background,
                        border: Border(top: BorderSide(color: p.border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _input,
                              minLines: 1,
                              maxLines: 4,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _send(c, list),
                              decoration: const InputDecoration(hintText: 'Ask about this book…'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            onPressed: _thinking ? null : () => _send(c, list),
                            icon: const Icon(Icons.arrow_upward_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _intro(AppPalette p, Chat c, List<Message> list, String? subject) => Padding(
    padding: const EdgeInsets.only(top: 30),
    child: Column(
      children: [
        const Pix('owl', size: 72),
        const SizedBox(height: 6),
        Text('Ask me anything', style: pixel(22, color: p.ink)),
        Text('I answer only from ${c.book?['title'] ?? 'this book'}.', style: TextStyle(color: p.inkSoft)),
        const SizedBox(height: 18),
        for (final (i, s) in (_starters[subject] ?? const <String>[]).indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Pill(s, tint: i, onTap: widget.readOnly ? null : () => _send(c, list, s)),
          ),
      ],
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, this.onSource});
  final Message message;
  final void Function(Source)? onSource;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final user = message.isUser;
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.84),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: user ? p.tint(0) : p.paper,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(user ? 18 : 4),
              bottomRight: Radius.circular(user ? 4 : 18),
            ),
            border: Border.all(color: p.border, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              user
                  ? Text(message.content, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))
                  : MarkdownBody(
                      data: message.content,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
                        p: TextStyle(fontSize: 15, height: 1.5, color: p.ink),
                        blockquoteDecoration: BoxDecoration(
                          color: p.tint(1).withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border(left: BorderSide(color: p.primary, width: 4)),
                        ),
                        blockquotePadding: const EdgeInsets.all(12),
                      ),
                    ),
              if (message.sources.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final (i, s) in message.sources.indexed)
                      Pill(s.label, tint: i + 1, icon: Icons.bookmark_outline_rounded, onTap: () => onSource?.call(s)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
