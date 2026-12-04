import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';
import 'school_id_field.dart';

/// Shown to a signed-in account that has no school ID yet (for example, the first Google
/// sign-in). Email or Google alone can't tell a student from a teacher; the school ID can.
class VerifySchoolIdScreen extends ConsumerStatefulWidget {
  const VerifySchoolIdScreen({super.key, required this.profile});
  final Profile profile;
  @override
  ConsumerState<VerifySchoolIdScreen> createState() => _VerifySchoolIdScreenState();
}

class _VerifySchoolIdScreenState extends ConsumerState<VerifySchoolIdScreen> {
  final _code = TextEditingController();
  bool _busy = false;

  Future<void> _claim() async {
    if (_code.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final r = await ref.read(repoProvider).claimSchoolId(_code.text);
      switch (r) {
        case 'student' || 'teacher':
          ref.invalidate(profileProvider); // the shell rebuilds as student or teacher
        case 'taken':
          _toast('That school ID is already linked to another account');
        case 'already_verified':
          ref.invalidate(profileProvider);
        default:
          _toast('School ID not found. Check the ID your school gave you');
      }
    } catch (e) {
      _toast('Could not check the ID: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final email = sb.auth.currentUser?.email ?? '';
    return Scaffold(
      body: DottedBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Pix('school', size: 72)),
                    const SizedBox(height: 8),
                    Text(
                      'One last step',
                      textAlign: TextAlign.center,
                      style: pixel(30, color: p.ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Hi ${widget.profile.firstName}! Enter the ID your school gave you. '
                      'It tells BookSage whether you are a student or a teacher.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.inkSoft, height: 1.4),
                    ),
                    const SizedBox(height: 24),
                    TabCard(
                      label: 'School ID',
                      sprite: 'idcard',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SchoolIdField(controller: _code, onSubmitted: _claim),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _busy ? null : _claim,
                            child: _busy
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2.5),
                                  )
                                : const Text('Continue'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Signed in as $email',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.inkSoft, fontSize: 13),
                    ),
                    TextButton(
                      onPressed: () => ref.read(repoProvider).signOut(),
                      child: const Text('Use a different account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
