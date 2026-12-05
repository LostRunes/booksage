import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/palettes.dart';
import 'pixel_art.dart';

export 'pixel_art.dart';

/// Dotted journal paper behind a screen.
class DottedBackground extends StatelessWidget {
  const DottedBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return CustomPaint(painter: _DotsPainter(p.dot), child: child);
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const gap = 22.0;
    for (double y = gap / 2; y < size.height; y += gap) {
      for (double x = gap / 2; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.3, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}

/// A card with a little coloured tab on top, like "QUEST LOG" in a paper planner.
class TabCard extends StatelessWidget {
  const TabCard({
    super.key,
    required this.label,
    required this.child,
    this.sprite,
    this.tint = 0,
    this.trailing,
    this.footer,
    this.header,
    this.padding = const EdgeInsets.fromLTRB(16, 18, 16, 16),
  });

  final String label;
  final String? sprite;
  final int tint;
  final Widget child;
  final Widget? trailing;
  final String? footer;

  /// Replaces the single label tab, e.g. with several tabs to choose from.
  final Widget? header;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final tabColor = p.tint(tint);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header ??
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  margin: const EdgeInsets.only(left: 14),
                  padding: const EdgeInsets.fromLTRB(12, 7, 14, 6),
                  decoration: BoxDecoration(
                    color: tabColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    border: Border(
                      top: BorderSide(color: p.border, width: 1.5),
                      left: BorderSide(color: p.border, width: 1.5),
                      right: BorderSide(color: p.border, width: 1.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (sprite != null) ...[Pix(sprite!, size: 18), const SizedBox(width: 6)],
                      Text(label.toUpperCase(), style: pixel(13, color: p.ink)),
                    ],
                  ),
                ),
                const Spacer(),
                if (trailing != null) Padding(padding: const EdgeInsets.only(right: 6, bottom: 2), child: trailing!),
              ],
            ),
        Container(
          decoration: BoxDecoration(
            color: p.paper,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.border, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: p.border.withValues(alpha: p.isDark ? 0.0 : 0.7),
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(padding: padding, child: child),
              if (footer != null)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: tabColor.withValues(alpha: 0.6),
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                  ),
                  child: Text(
                    footer!,
                    textAlign: TextAlign.center,
                    style: pixel(11, color: p.inkSoft),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Chunky segmented progress bar (XP / progress).
class PixelBar extends StatelessWidget {
  const PixelBar({super.key, required this.value, this.segments = 10, this.color, this.height = 12});
  final double value;
  final int segments;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final filled = (value.clamp(0, 1) * segments).round();
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        border: Border.all(color: p.ink.withValues(alpha: 0.6), width: 1.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: List.generate(
          segments,
          (i) => Expanded(
            child: Container(
              height: height,
              margin: EdgeInsets.only(right: i == segments - 1 ? 0 : 2),
              color: i < filled ? (color ?? p.secondary) : p.border.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded sticker with a slight tilt, like the journal stickers.
class Sticker extends StatelessWidget {
  const Sticker({super.key, required this.text, this.tint = 0, this.angle = -0.03, this.sprite});
  final String text;
  final int tint;
  final double angle;
  final String? sprite;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: p.tint(tint),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.ink.withValues(alpha: 0.15), width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sprite != null) ...[Pix(sprite!, size: 30), const SizedBox(width: 10)],
            Flexible(
              child: Text(text, style: pixel(15, color: p.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small rounded label like "3 tasks" or "Ch. 4 · p. 12".
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.tint = 0, this.onTap, this.icon, this.sprite});
  final String text;
  final int tint;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? sprite;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Material(
      color: p.tint(tint),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 14, color: p.ink), const SizedBox(width: 4)],
              if (sprite != null) ...[Pix(sprite!, size: 16), const SizedBox(width: 5)],
              Text(
                text,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A pixel-art sprite in a rounded square tile.
class SpriteTile extends StatelessWidget {
  const SpriteTile(this.sprite, {super.key, this.color, this.size = 48});
  final String sprite;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color ?? p.tint(0),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: p.ink.withValues(alpha: 0.12), width: 1.5),
      ),
      child: Pix(sprite, size: size * 0.62),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.sprite, required this.title, this.body, this.action});
  final String sprite;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Pix(sprite, size: 64),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: pixel(18, color: p.ink),
            ),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.inkSoft),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    sprite: 'leaf_autumn',
    title: 'Something went wrong',
    body: '$error',
    action: onRetry == null ? null : OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
  );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator(strokeWidth: 3));
}

/// Parses "#89D385" into a Color.
Color hexColor(String? hex, Color fallback) {
  if (hex == null) return fallback;
  final h = hex.replaceFirst('#', '');
  final v = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
  return v == null ? fallback : Color(v);
}

/// A book's colour softened so dark themes stay easy on the eyes.
Color bookTint(BuildContext context, String? hex) {
  final p = AppPalette.of(context);
  final c = hexColor(hex, p.tint(0));
  return p.isDark ? Color.lerp(c, p.paper, 0.72)! : Color.lerp(c, Colors.white, 0.45)!;
}

double tilt(int i) => (i.isEven ? -1 : 1) * 0.02 * (1 + math.min(i, 2));
