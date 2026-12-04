import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../features/auth/login_screen.dart';
import '../features/chat/chat_screen.dart';
import '../features/library/book_screen.dart';
import '../features/library/quiz_screen.dart';
import '../features/library/topic_screen.dart';
import '../features/shell/shell.dart';

/// Re-runs the redirect whenever the user signs in or out.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh() {
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((_) => notifyListeners());
  }
  late final StreamSubscription _sub;
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh();
  ref.onDispose(refresh.dispose);
  return GoRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      final signedIn = Supabase.instance.client.auth.currentSession != null;
      final atLogin = state.matchedLocation == '/login';
      if (!signedIn) return atLogin ? null : '/login';
      if (atLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/', builder: (_, _) => const Shell()),
      GoRoute(
        path: '/book/:id',
        builder: (_, s) => BookScreen(bookId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/topic/:id',
        builder: (_, s) => TopicScreen(topicId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/quiz/:id',
        builder: (_, s) => QuizScreen(topicId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (_, s) => ChatScreen(chatId: s.pathParameters['id']!, readOnly: s.uri.queryParameters['ro'] == '1'),
      ),
    ],
  );
});
