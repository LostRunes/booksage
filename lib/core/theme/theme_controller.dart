import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridden in main() with the loaded instance.
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

/// A palette id (default 'matcha', Matcha Latte) or 'system' (Matcha by day, Forest Night by night).
class ThemeController extends Notifier<String> {
  static const _key = 'theme_id';

  @override
  String build() => ref.read(prefsProvider).getString(_key) ?? 'matcha';

  void set(String id) {
    state = id;
    ref.read(prefsProvider).setString(_key, id);
  }
}

final themeIdProvider = NotifierProvider<ThemeController, String>(ThemeController.new);
