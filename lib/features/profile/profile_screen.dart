import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../core/theme/theme_controller.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';

const _avatars = ['🌱', '🍵', '🍉', '🌸', '🦊', '🐢', '🦉', '🐱', '🌻', '🍄', '⭐', '🐸'];

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _setAvatar(BuildContext context, WidgetRef ref) async {
    final emoji = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Wrap(spacing: 12, runSpacing: 12, children: [
            for (final e in _avatars)
              InkWell(onTap: () => Navigator.pop(ctx, e), child: EmojiTile(e, size: 56)),
          ]),
        ),
      ),
    );
    if (emoji == null) return;
    await ref.read(repoProvider).updateProfile({'avatar_emoji': emoji});
    ref.invalidate(profileProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final profile = ref.watch(profileProvider).value;
    final themeId = ref.watch(themeIdProvider);

    return DottedBackground(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
          children: [
            Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () => _setAvatar(context, ref),
                child: EmojiTile(profile?.emoji ?? '🌱', size: 96, color: p.tint(2)),
              ),
            ),
            const SizedBox(height: 10),
            Text(profile?.name ?? '', textAlign: TextAlign.center, style: pixel(26, color: p.ink)),
            const SizedBox(height: 6),
            Center(
              child: Pill(profile?.isTeacher == true ? '🍎 Teacher' : '🎒 Student · LV ${profile?.level ?? 1}', tint: 0),
            ),
            if (profile?.schoolId != null) ...[
              const SizedBox(height: 6),
              Text('🪪 ${profile!.schoolId} · ${profile.school ?? ''}',
                  textAlign: TextAlign.center, style: TextStyle(color: p.inkSoft, fontSize: 13)),
            ],
            const SizedBox(height: 26),
            TabCard(
              label: 'Theme',
              emoji: '🎨',
              tint: 1,
              child: Column(children: [
                _ThemeTile(
                  selected: themeId == 'system',
                  name: 'Match my phone',
                  subtitle: 'Matcha by day · Forest Night by night',
                  colors: [AppPalette.matcha.tint(0), AppPalette.matcha.primary, AppPalette.forest.background, AppPalette.forest.primary],
                  onTap: () => ref.read(themeIdProvider.notifier).set('system'),
                ),
                for (final t in AppPalette.all)
                  _ThemeTile(
                    selected: themeId == t.id,
                    name: '${t.emoji}  ${t.name}',
                    subtitle: t.isDark ? 'Dark' : 'Light',
                    colors: [t.background, ...t.tints.take(3), t.primary],
                    onTap: () {
                      ref.read(themeIdProvider.notifier).set(t.id);
                      ref.read(repoProvider).updateProfile({'theme': t.id});
                    },
                  ),
              ]),
            ),
            const SizedBox(height: 22),
            TabCard(
              label: 'About',
              emoji: '🌼',
              tint: 3,
              child: Text(
                'BookSage answers questions from open textbooks by OpenStax (Rice University), '
                'licensed CC BY 4.0: Biology 2e, U.S. History and American Government 3e.',
                style: TextStyle(color: p.inkSoft, height: 1.4),
              ),
            ),
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: () => ref.read(repoProvider).signOut(),
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.selected,
    required this.name,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });
  final bool selected;
  final String name;
  final String subtitle;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? p.tint(0) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? p.primary : p.border, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              for (final c in colors)
                Container(
                  width: 18,
                  height: 30,
                  margin: const EdgeInsets.only(right: 3),
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: p.ink.withValues(alpha: 0.15)),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(subtitle, style: TextStyle(color: p.inkSoft, fontSize: 12)),
                ]),
              ),
              if (selected) Icon(Icons.check_circle_rounded, color: p.primary),
            ]),
          ),
        ),
      ),
    );
  }
}
