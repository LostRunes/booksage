import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/router.dart';
import 'core/config/env.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/palettes.dart';
import 'core/theme/theme_controller.dart';
import 'features/splash/splash.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  if (Env.missingKeys.isNotEmpty) {
    debugPrint('Missing build config: ${Env.missingKeys.join(', ')}. Run with --dart-define-from-file=.env');
    runApp(const _MissingConfigApp());
    return;
  }
  await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabaseAnonKey);

  runApp(ProviderScope(overrides: [prefsProvider.overrideWithValue(prefs)], child: const BookSageApp()));
}

class BookSageApp extends ConsumerWidget {
  const BookSageApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(themeIdProvider);
    final router = ref.watch(routerProvider);
    final light = id == 'system' ? AppPalette.matcha : AppPalette.byId(id);
    final dark = id == 'system' ? AppPalette.forest : AppPalette.byId(id);
    return MaterialApp.router(
      title: 'BookSage',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(light),
      darkTheme: buildTheme(dark),
      themeMode: id == 'system' ? ThemeMode.system : (light.isDark ? ThemeMode.dark : ThemeMode.light),
      routerConfig: router,
      // Animated splash on every launch, over whatever screen the app opens on.
      builder: (context, child) => SplashGate(child: child ?? const SizedBox()),
    );
  }
}

class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();
  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildTheme(AppPalette.matcha),
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Missing build config: ${Env.missingKeys.join(', ')}\n\n'
            'Run with:\nflutter run --dart-define-from-file=.env',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
