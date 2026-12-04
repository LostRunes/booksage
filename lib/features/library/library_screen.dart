import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final books = ref.watch(booksProvider);
    return DottedBackground(
      child: SafeArea(
        child: books.when(
          loading: () => const Loading(),
          error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(booksProvider)),
          data: (list) => RefreshIndicator(
            onRefresh: () => ref.refresh(booksProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
              children: [
                Text('Library', style: pixel(28, color: p.ink)),
                Text('Open textbooks used in US schools', style: TextStyle(color: p.inkSoft)),
                const SizedBox(height: 18),
                for (final (i, b) in list.indexed) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => context.push('/book/${b.id}'),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: p.paper,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: p.border, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: p.border.withValues(alpha: p.isDark ? 0 : .7),
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Transform.rotate(
                            angle: tilt(i),
                            child: Container(
                              width: 74,
                              height: 96,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: bookTint(context, b.color),
                                borderRadius: const BorderRadius.horizontal(
                                  left: Radius.circular(6),
                                  right: Radius.circular(14),
                                ),
                                border: Border(left: BorderSide(color: p.ink.withValues(alpha: 0.35), width: 6)),
                              ),
                              child: Pix(b.cover, size: 44),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Pill(b.subject, tint: i),
                                const SizedBox(height: 6),
                                Text(b.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                                Text(b.gradeBand, style: TextStyle(color: p.inkSoft, fontSize: 12)),
                                const SizedBox(height: 6),
                                Text(
                                  b.description,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: p.inkSoft, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Book text: OpenStax, Rice University, CC BY 4.0. Access for free at openstax.org.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.inkSoft, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
