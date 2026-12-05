import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/palettes.dart';
import '../../data/repo.dart';
import '../../ui/widgets.dart';
import 'school_id_field.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _schoolId = TextEditingController();
  String _role = 'student'; // what the person says they are; the school ID decides for real
  bool _signUp = false;
  bool _busy = false;
  bool _hide = true;

  Future<void> _submit() async {
    final repo = ref.read(repoProvider);
    if (_signUp) {
      if (_name.text.trim().isEmpty) return _toast('Please enter your name');
      if (_password.text.length < 6) return _toast('Password needs at least 6 characters');
      if (_schoolId.text.trim().isEmpty) return _toast('Enter the school ID your school gave you');
    }
    setState(() => _busy = true);
    try {
      if (_signUp) {
        // Check the ID first so a wrong one gets a clear message instead of a half-made account.
        final status = await repo.checkSchoolId(_schoolId.text);
        if (status == 'taken') return _toast('That school ID is already linked to another account');
        if (status == 'invalid') return _toast('School ID not found. Check the ID your school gave you');
        final signedIn = await repo.signUp(_name.text, _email.text, _password.text, _schoolId.text);
        if (!signedIn) _toast('Almost there! Check your email to confirm your account, then sign in.');
      } else {
        await repo.signIn(_email.text, _password.text);
        // The account's real role comes from its school ID. If it differs from the choice above, say so.
        final real = (await repo.profile())?.role;
        if ((real == 'student' || real == 'teacher') && real != _role) {
          _toast(
            real == 'teacher'
                ? 'This is a teacher account, so you will see the teacher dashboard.'
                : 'This is a student account, so you will see the student home.',
          );
        }
      }
    } on AuthException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      await ref.read(repoProvider).signInWithGoogle();
    } on AuthException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('Google sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) {
    // After a successful sign-in the router may already have left this screen.
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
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
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Image.asset('assets/logo.png', width: 112, height: 112),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'BookSage',
                      textAlign: TextAlign.center,
                      style: pixel(40, color: p.ink),
                    ),
                    Text(
                      'Read · Ask · Level up',
                      textAlign: TextAlign.center,
                      style: pixel(15, color: p.inkSoft),
                    ),
                    const SizedBox(height: 28),
                    TabCard(
                      label: _role,
                      tint: _role == 'teacher' ? 3 : 0,
                      // Two folder tabs: Student and Teacher. The picked one stands taller, with a bold border.
                      header: Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _RoleTab(
                              sprite: 'backpack',
                              label: 'Student',
                              tint: 0,
                              selected: _role == 'student',
                              onTap: () => setState(() => _role = 'student'),
                            ),
                            const SizedBox(width: 8),
                            _RoleTab(
                              sprite: 'apple',
                              label: 'Teacher',
                              tint: 3,
                              selected: _role == 'teacher',
                              onTap: () => setState(() => _role = 'teacher'),
                            ),
                          ],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_signUp) ...[
                            TextField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                hintText: 'Your name',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(hintText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _password,
                            obscureText: _hide,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              hintText: _signUp ? 'Password (6+ characters)' : 'Password',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                onPressed: () => setState(() => _hide = !_hide),
                              ),
                            ),
                          ),
                          if (_signUp) ...[
                            const SizedBox(height: 12),
                            SchoolIdField(
                              controller: _schoolId,
                              onStatus: (s) => setState(() {
                                // The ID decides the role, so the highlighted choice follows it.
                                if (s == 'student' || s == 'teacher') _role = s!;
                              }),
                              onSubmitted: _submit,
                            ),
                          ],
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2.5),
                                  )
                                : Text(
                                    _signUp
                                        ? (_role == 'teacher' ? 'Create teacher account' : 'Create student account')
                                        : (_role == 'teacher' ? 'Sign in as teacher' : 'Start studying'),
                                  ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _google,
                            icon: const Text('G', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                            label: const Text('Continue with Google'),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _signUp = !_signUp),
                            child: Text(_signUp ? 'I already have an account' : 'New here? Create an account'),
                          ),
                        ],
                      ),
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

/// One folder tab above the login card ("Student" or "Teacher"). The selected tab is taller,
/// fully coloured, has a thick border in the theme colour and a check mark; the other is faded.
class _RoleTab extends StatelessWidget {
  const _RoleTab({
    required this.sprite,
    required this.label,
    required this.tint,
    required this.selected,
    required this.onTap,
  });
  final String sprite;
  final String label;
  final int tint;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final side = BorderSide(color: selected ? p.primary : p.border, width: selected ? 2.5 : 1.5);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.fromLTRB(12, selected ? 11 : 7, 14, selected ? 8 : 6),
          decoration: BoxDecoration(
            color: selected ? p.tint(tint) : p.tint(tint).withValues(alpha: 0.45),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            border: Border(top: side, left: side, right: side),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Opacity(
                opacity: selected ? 1 : 0.5,
                child: Pix(sprite, size: selected ? 20 : 18),
              ),
              const SizedBox(width: 6),
              Text(label.toUpperCase(), style: pixel(selected ? 14 : 13, color: selected ? p.ink : p.inkSoft)),
              if (selected) ...[const SizedBox(width: 6), Icon(Icons.check_circle_rounded, size: 16, color: p.primary)],
            ],
          ),
        ),
      ),
    );
  }
}
