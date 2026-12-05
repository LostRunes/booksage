import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../ui/pixel_art.dart';

/// Plays a short animated splash over the app on every launch, then fades away:
/// the logo pops in, "BookSage" types out letter by letter, the tagline fades in,
/// little pixel sparkles twinkle and a pixel loading bar fills.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});
  final Widget child;
  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 2600);
  late final AnimationController _c = AnimationController(vsync: this, duration: _total)..forward();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child, // the app loads underneath while the splash plays
        if (!_done)
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              // Last 15%: fade the whole splash out.
              final out = Curves.easeIn.transform(_interval(_c.value, 0.85, 1));
              return IgnorePointer(
                ignoring: _c.value > 0.85,
                child: Opacity(
                  opacity: 1 - out,
                  child: _SplashView(t: _c.value),
                ),
              );
            },
          ),
      ],
    );
  }
}

double _interval(double t, double begin, double end) => ((t - begin) / (end - begin)).clamp(0.0, 1.0);

class _SplashView extends StatelessWidget {
  const _SplashView({required this.t});
  final double t;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    // Timeline (t from 0 to 1 over 2.6 s):
    final logo = Curves.elasticOut.transform(_interval(t, 0.0, 0.35)); // pop with a bounce
    final tilt = math.sin(_interval(t, 0.12, 0.42) * math.pi * 2) * 0.08 * (1 - _interval(t, 0.12, 0.42));
    const name = 'BookSage';
    final letters = (name.length * _interval(t, 0.25, 0.55)).ceil(); // typed letter by letter
    final tagline = Curves.easeOut.transform(_interval(t, 0.52, 0.68));
    final bar = Curves.easeInOut.transform(_interval(t, 0.40, 0.85));

    return Material(
      color: p.background,
      child: Stack(
        children: [
          // Twinkling pixel sparkles around the logo.
          for (final s in _sparkles)
            Align(
              alignment: Alignment(s.x, s.y),
              child: Opacity(
                opacity: _twinkle(t, s.delay),
                child: Transform.scale(
                  scale: 0.6 + 0.6 * _twinkle(t, s.delay),
                  child: _PixelSparkle(color: p.tint(s.tint), size: s.size),
                ),
              ),
            ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: tilt,
                  child: Transform.scale(
                    scale: logo,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            color: p.primary.withValues(alpha: 0.25),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(32),
                        child: Image.asset('assets/logo.png', width: 132, height: 132),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                // The full word sets the width, so the letters don't shift while typing.
                Stack(
                  children: [
                    Text(name, style: pixel(42, color: Colors.transparent)),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: name.substring(0, letters),
                            style: pixel(42, color: p.ink),
                          ),
                          if (letters < name.length && t > 0.25)
                            TextSpan(
                              text: '_',
                              style: pixel(42, color: p.primary),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Opacity(
                  opacity: tagline,
                  child: Transform.translate(
                    offset: Offset(0, 8 * (1 - tagline)),
                    child: Text('Read · Ask · Level up', style: pixel(16, color: p.inkSoft)),
                  ),
                ),
                const SizedBox(height: 28),
                _PixelBar(progress: bar, fill: p.primary, empty: p.border),
                const SizedBox(height: 10),
                Opacity(opacity: tagline, child: const Pix('owl', size: 30)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Each sparkle fades in and out once, starting at [delay].
  static double _twinkle(double t, double delay) {
    final x = _interval(t, delay, delay + 0.35);
    return math.sin(x * math.pi);
  }
}

const _sparkles = [
  (x: -0.62, y: -0.42, size: 14.0, tint: 0, delay: 0.10),
  (x: 0.60, y: -0.36, size: 18.0, tint: 2, delay: 0.20),
  (x: -0.70, y: 0.05, size: 10.0, tint: 3, delay: 0.32),
  (x: 0.72, y: 0.10, size: 12.0, tint: 1, delay: 0.38),
  (x: -0.40, y: 0.38, size: 16.0, tint: 4, delay: 0.46),
  (x: 0.45, y: 0.42, size: 10.0, tint: 0, delay: 0.52),
];

/// A four-pointed "plus" sparkle made of square pixels.
class _PixelSparkle extends StatelessWidget {
  const _PixelSparkle({required this.color, required this.size});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _SparklePainter(color));
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 5;
    final paint = Paint()..color = color;
    final edge = Paint()..color = Color.lerp(color, Colors.black, 0.25)!;
    for (final (x, y) in const [(2, 0), (2, 1), (0, 2), (1, 2), (2, 2), (3, 2), (4, 2), (2, 3), (2, 4)]) {
      canvas.drawRect(Rect.fromLTWH(x * u, y * u, u, u), (x == 2 && y == 2) ? edge : paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.color != color;
}

/// A chunky pixel loading bar: 12 blocks that fill in one by one.
class _PixelBar extends StatelessWidget {
  const _PixelBar({required this.progress, required this.fill, required this.empty});
  final double progress;
  final Color fill;
  final Color empty;
  static const _blocks = 12;

  @override
  Widget build(BuildContext context) {
    final lit = (progress * _blocks).floor();
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        border: Border.all(color: empty, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _blocks; i++)
            Container(
              width: 12,
              height: 12,
              margin: EdgeInsets.only(right: i == _blocks - 1 ? 0 : 3),
              color: i < lit ? fill : empty.withValues(alpha: 0.5),
            ),
        ],
      ),
    );
  }
}
