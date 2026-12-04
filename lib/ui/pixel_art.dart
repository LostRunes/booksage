import 'package:flutter/material.dart';

import 'sprites.g.dart';

/// Picture icons (backgrounds removed by tools/cutout.py). These names show the picture;
/// every other name is a pixel sprite.
const kSpriteImages = {
  'backpack': 'assets/images/backpack.png',
  'books': 'assets/images/books.png',
  'chat': 'assets/images/chat.png',
  'question': 'assets/images/question.png',
  'target': 'assets/images/target.png',
  'cover_bio': 'assets/images/cover_bio.png',
  'cover_history': 'assets/images/cover_history.png',
  'cover_civics': 'assets/images/cover_civics.png',
};

/// One of BookSage's icons: a picture from [kSpriteImages], or a pixel sprite drawn in
/// tools/sprites.py (crisp at any size). Never an emoji.
class Pix extends StatelessWidget {
  const Pix(this.name, {super.key, this.size = 24});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = kSpriteImages[name];
    if (image != null) {
      return Image.asset(
        image,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: name == 'chat' ? FilterQuality.none : FilterQuality.medium,
      );
    }
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _SpritePainter(kSprites[name] ?? kSprites['book']!)),
    );
  }
}

class _SpritePainter extends CustomPainter {
  _SpritePainter(this.rows);
  final List<String> rows;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / rows.first.length;
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      for (var x = 0; x < row.length; x++) {
        final c = kSpriteColors[row[x]];
        if (c == null) continue;
        paint.color = Color(c);
        // A hair of overlap so no seams show between cells on fractional sizes.
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SpritePainter old) => old.rows != rows;
}

/// Avatars a user can pick on the profile screen.
const kAvatars = [
  'sprout',
  'teacup',
  'melon',
  'blossom',
  'fox',
  'owl',
  'cat',
  'sunflower',
  'mushroom',
  'star',
  'clover',
  'apple',
];

/// Accounts made before the pixel art stored an emoji; map those to sprites.
const _legacy = {
  '🌱': 'sprout',
  '🍵': 'teacup',
  '🍉': 'melon',
  '🌸': 'blossom',
  '🦊': 'fox',
  '🐢': 'clover',
  '🦉': 'owl',
  '🐱': 'cat',
  '🌻': 'sunflower',
  '🍄': 'mushroom',
  '⭐': 'star',
  '🐸': 'clover',
};

/// Sprite for a stored avatar value (sprite name or old emoji).
String avatarSprite(String? v) => kSprites.containsKey(v) ? v! : (_legacy[v] ?? 'sprout');

bool _known(String? v) => kSprites.containsKey(v) || kSpriteImages.containsKey(v);

/// Sprite for a book cover (from books.cover_emoji).
String bookSprite(String? v) => _known(v)
    ? v!
    : const {'🏛️': 'cover_civics', '🏛': 'cover_civics', '📜': 'cover_history', '🌱': 'cover_bio'}[v] ?? 'book';
