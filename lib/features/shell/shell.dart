import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repo.dart';
import '../../ui/widgets.dart';
import '../auth/verify_school_id_screen.dart';
import '../tour/tour.dart';
import '../chat/chats_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../profile/profile_screen.dart';

/// Bottom-nav home. Students get Home; teachers get the Dashboard in its place.
class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  int _index = 0;

  void _openTab(int i) {
    if (mounted) setState(() => _index = i);
  }

  @override
  void initState() {
    super.initState();
    TourNav.openTab = _openTab;
  }

  @override
  void dispose() {
    if (TourNav.openTab == _openTab) TourNav.openTab = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    return profile.when(
      loading: () => const Scaffold(body: Loading()),
      error: (e, _) => Scaffold(body: ErrorView(e, onRetry: () => ref.invalidate(profileProvider))),
      data: (p) {
        // No school ID yet (e.g. first Google sign-in): ask for it before anything else.
        if (p != null && p.isPending) return VerifySchoolIdScreen(profile: p);
        final teacher = p?.isTeacher ?? false;
        final pages = [
          teacher ? const DashboardScreen() : HomeScreen(onOpenTab: (i) => setState(() => _index = i)),
          const LibraryScreen(),
          const ChatsScreen(),
          const ProfileScreen(),
        ];
        return TourLauncher(
          child: Scaffold(
            body: IndexedStack(index: _index, children: pages),
            bottomNavigationBar: NavigationBar(
              key: TourKeys.navBar,
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                teacher
                    ? const NavigationDestination(
                        icon: Icon(Icons.insights_outlined),
                        selectedIcon: Icon(Icons.insights),
                        label: 'Dashboard',
                      )
                    : const NavigationDestination(
                        icon: Icon(Icons.home_outlined),
                        selectedIcon: Icon(Icons.home_rounded),
                        label: 'Home',
                      ),
                const NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book_rounded),
                  label: 'Library',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.chat_bubble_outline_rounded),
                  selectedIcon: Icon(Icons.chat_bubble_rounded),
                  label: 'Ask Sage',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.face_outlined),
                  selectedIcon: Icon(Icons.face_rounded),
                  label: 'Me',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
