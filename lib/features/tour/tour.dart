import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../core/theme/theme_controller.dart';
import '../../data/repo.dart';
import '../../ui/pixel_art.dart';

/// Anchors the tour points at. Each is attached once, with KeyedSubtree, on the screen it marks.
abstract final class TourKeys {
  static final navBar = GlobalKey(debugLabel: 'tour-nav');
  static final playerCard = GlobalKey(debugLabel: 'tour-player');
  static final questLog = GlobalKey(debugLabel: 'tour-quests');
  static final continueReading = GlobalKey(debugLabel: 'tour-continue');
  static final quickAccess = GlobalKey(debugLabel: 'tour-quick');
  static final dashStats = GlobalKey(debugLabel: 'tour-dash-stats');
  static final dashPerBook = GlobalKey(debugLabel: 'tour-dash-book');
  static final dashRecent = GlobalKey(debugLabel: 'tour-dash-recent');
}

/// Lets the tour switch the bottom-nav tab. The shell sets this; the tour always runs on the
/// first tab (Home, or Dashboard for teachers), because that's where its cards are.
abstract final class TourNav {
  static void Function(int tab)? openTab;
}

/// One stop on the tour. [target] null = a card in the middle of the screen.
/// [slice] picks one of [sliceCount] equal parts of the target (the bottom-bar tabs).
class TourStep {
  const TourStep(this.sprite, this.title, this.body, {this.target, this.slice, this.sliceCount = 4});
  final String sprite;
  final String title;
  final String body;
  final GlobalKey? target;
  final int? slice;
  final int sliceCount;
}

List<TourStep> _studentSteps(String name) => [
  TourStep(
    'owl',
    'Hi $name, welcome to BookSage!',
    "I'm Sage. Let me show you around. It takes about a minute. Tap Next to go on, or Skip to explore by yourself.",
  ),
  TourStep(
    'star',
    'Your player card',
    'Your level, XP, study streak and quiz accuracy. Reading topics, finishing quizzes and ticking off tasks all earn XP.',
    target: TourKeys.playerCard,
  ),
  TourStep(
    'scroll',
    'Quest log',
    "Plan today's study here. Add a task like \"Read 4.2\" and tick it when you're done for +5 XP.",
    target: TourKeys.questLog,
  ),
  TourStep(
    'bookmark',
    'Continue reading',
    'The last topic you opened waits for you here, so you can jump straight back in.',
    target: TourKeys.continueReading,
  ),
  TourStep(
    'leaf',
    'Quick access',
    'Shortcuts to the library, the chat, practice quizzes and themes.',
    target: TourKeys.quickAccess,
  ),
  TourStep(
    'books',
    'Library',
    'All your books, by chapter and topic. Each topic has READ, KEY TERMS and PRACTICE tabs. Finishing a topic gives +20 XP.',
    target: TourKeys.navBar,
    slice: 1,
  ),
  TourStep(
    'chat',
    'Ask Sage',
    'Ask questions about a book. Sage answers only from that book and shows the chapter and page it used. '
        'Tap a source to read the passage. Your chats are saved, and you can keep as many as you like.',
    target: TourKeys.navBar,
    slice: 2,
  ),
  TourStep(
    'palette',
    'Me',
    'Change your name, your picture and the colour theme. You can also take this tour again from here.',
    target: TourKeys.navBar,
    slice: 3,
  ),
  TourStep('heart', "You're all set!", 'Have fun studying. Small steps every day add up.'),
];

List<TourStep> _teacherSteps(String name) => [
  TourStep(
    'owl',
    'Welcome, $name!',
    "I'm Sage. This quick tour shows how to follow what your students are asking. Tap Next to go on, or Skip.",
  ),
  TourStep(
    'chart',
    'Class at a glance',
    'Total questions, active students, chats and quiz accuracy.',
    target: TourKeys.dashStats,
  ),
  TourStep(
    'books',
    'Questions per book',
    'Which books get the most questions. Below this, see questions per chapter, the last 14 days and the most curious students.',
    target: TourKeys.dashPerBook,
  ),
  TourStep(
    'chat',
    'Recent questions',
    "The latest questions students asked. Tap one to read the whole chat (read-only).",
    target: TourKeys.dashRecent,
  ),
  TourStep(
    'books',
    'Library',
    'The same books your students read, with topics, key terms and quizzes.',
    target: TourKeys.navBar,
    slice: 1,
  ),
  TourStep(
    'chat',
    'Ask Sage',
    'Try the book chat yourself. It answers only from the book and cites the page.',
    target: TourKeys.navBar,
    slice: 2,
  ),
  TourStep('palette', 'Me', 'Your name, picture, theme, and this tour again.', target: TourKeys.navBar, slice: 3),
  TourStep('heart', "That's it!", 'Your dashboard updates as students ask questions. Pull down to refresh.'),
];

String _doneKey() => 'tour_done_${sb.auth.currentUser?.id ?? 'guest'}';

/// Shows the tour if this account hasn't seen it on this phone (or always, with [force]).
Future<void> startTour(BuildContext context, WidgetRef ref, {bool force = false}) async {
  if (_tourRunning) return; // a double tap on "Take the app tour again" must not stack two tours
  _tourRunning = true;
  try {
    await _startTour(context, ref, force: force);
  } finally {
    _tourRunning = false;
  }
}

bool _tourRunning = false;

Future<void> _startTour(BuildContext context, WidgetRef ref, {bool force = false}) async {
  final prefs = ref.read(prefsProvider);
  if (!force && (prefs.getBool(_doneKey()) ?? false)) return;
  final profile = await ref.read(profileProvider.future);
  if (profile == null || profile.isPending || !context.mounted) return;
  final steps = profile.isTeacher ? _teacherSteps(profile.firstName) : _studentSteps(profile.firstName);
  // Restarted from the Me tab: go to Home first, and give it a moment to lay out its cards.
  TourNav.openTab?.call(0);
  await Future<void>.delayed(const Duration(milliseconds: 400));
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, _, _) => _TourView(steps: steps),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ),
  );
  await prefs.setBool(_doneKey(), true);
}

class _TourView extends StatefulWidget {
  const _TourView({required this.steps});
  final List<TourStep> steps;
  @override
  State<_TourView> createState() => _TourViewState();
}

class _TourViewState extends State<_TourView> {
  int _i = 0;
  Rect? _hole;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(0));
  }

  /// Moves to step [i]. A step whose target isn't on screen (e.g. "Continue reading" before
  /// any topic was opened) is skipped in the direction of travel.
  Future<void> _show(int i, {int dir = 1}) async {
    final step = widget.steps[i];
    Rect? hole;
    final ctx = step.target?.currentContext;
    final empty =
        step.target != null && (ctx == null || ((ctx.findRenderObject() as RenderBox?)?.size.height ?? 0) < 24);
    if (empty) {
      final j = i + dir;
      if (j >= 0 && j < widget.steps.length) return _show(j, dir: dir);
      if (j >= widget.steps.length && mounted) Navigator.pop(context);
      return;
    }
    if (ctx != null && ctx.mounted) {
      // Scroll the marked widget into view first (e.g. the quest log further down Home).
      if (step.target != TourKeys.navBar) {
        await Scrollable.ensureVisible(ctx, alignment: 0.3, duration: const Duration(milliseconds: 300));
      }
      if (!ctx.mounted || !mounted) return;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final r = box.localToGlobal(Offset.zero) & box.size;
        if (step.slice != null) {
          final w = r.width / step.sliceCount;
          hole = Rect.fromLTWH(r.left + w * step.slice!, r.top, w, r.height);
        } else {
          hole = r;
        }
        // Long cards (e.g. a list of 20 questions): spotlight just the top, so the tip card still fits.
        final maxH = MediaQuery.sizeOf(context).height * 0.3;
        if (hole.height > maxH) hole = Rect.fromLTWH(hole.left, hole.top, hole.width, maxH);
        hole = hole.inflate(6);
      }
    }
    if (mounted) {
      setState(() {
        _i = i;
        _hole = hole;
      });
    }
  }

  void _next() => _i == widget.steps.length - 1 ? Navigator.pop(context) : _show(_i + 1);
  void _back() => _i == 0 ? null : _show(_i - 1, dir: -1);

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final step = widget.steps[_i];
    final size = MediaQuery.sizeOf(context);
    final hole = _hole;
    final below = hole == null || hole.center.dy < size.height / 2; // card goes below the spotlight

    final card = Material(
      color: p.paper,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.primary, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Pix(step.sprite, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(step.title, style: pixel(19, color: p.ink)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(step.body, style: TextStyle(color: p.ink, height: 1.45, fontSize: 14.5)),
            const SizedBox(height: 8),
            Row(
              children: [
                Text('${_i + 1} / ${widget.steps.length}', style: pixel(12, color: p.inkSoft)),
                const Spacer(),
                if (_i < widget.steps.length - 1)
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Skip')),
                if (_i > 0) TextButton(onPressed: _back, child: const Text('Back')),
                const SizedBox(width: 4),
                FilledButton(onPressed: _next, child: Text(_i == widget.steps.length - 1 ? 'Start' : 'Next')),
              ],
            ),
          ],
        ),
      ),
    );

    return PopScope(
      canPop: true,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: _next,
              child: CustomPaint(
                painter: _SpotlightPainter(hole: hole, ring: p.secondary, below: below),
              ),
            ),
          ),
          if (hole == null)
            Center(
              child: Padding(padding: const EdgeInsets.all(20), child: card),
            )
          else if (below)
            Positioned(left: 16, right: 16, top: hole.bottom + 22, child: card)
          else
            Positioned(left: 16, right: 16, bottom: size.height - hole.top + 22, child: card),
        ],
      ),
    );
  }
}

/// Dims the screen, cuts a rounded hole around the target and draws an arrow from the card to it.
class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter({required this.hole, required this.ring, required this.below});
  final Rect? hole;
  final Color ring;
  final bool below;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0xB0101512);
    final screen = Path()..addRect(Offset.zero & size);
    final h = hole;
    if (h == null) {
      canvas.drawPath(screen, dim);
      return;
    }
    final r = RRect.fromRectAndRadius(h, const Radius.circular(18));
    canvas.drawPath(Path.combine(PathOperation.difference, screen, Path()..addRRect(r)), dim);
    canvas.drawRRect(
      r,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    // Little arrow between the card and the spotlight.
    final x = h.center.dx.clamp(40.0, size.width - 40.0);
    final tip = below ? Offset(x, h.bottom + 4) : Offset(x, h.top - 4);
    final base = below ? h.bottom + 22 : h.top - 22;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(x - 11, base)
        ..lineTo(x + 11, base)
        ..close(),
      Paint()..color = ring,
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.hole != hole || old.ring != ring || old.below != below;
}

/// Starts the tour once, the first time a signed-in account reaches the main screen.
class TourLauncher extends ConsumerStatefulWidget {
  const TourLauncher({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<TourLauncher> createState() => _TourLauncherState();
}

class _TourLauncherState extends ConsumerState<TourLauncher> {
  @override
  void initState() {
    super.initState();
    // Wait for the launch splash to finish and the home cards to load, so the spotlight has something to point at.
    Timer(const Duration(milliseconds: 3000), () {
      if (mounted) startTour(context, ref);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
