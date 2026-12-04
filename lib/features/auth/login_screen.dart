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

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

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
                      label: _signUp ? 'New adventurer' : 'Welcome back',
                      sprite: _signUp ? 'star' : 'key',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'I am a',
                            style: TextStyle(color: p.inkSoft, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _RoleCard(
                                  sprite: 'backpack',
                                  label: 'Student',
                                  selected: _role == 'student',
                                  onTap: () => setState(() => _role = 'student'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _RoleCard(
                                  sprite: 'apple',
                                  label: 'Teacher',
                                  selected: _role == 'teacher',
                                  onTap: () => setState(() => _role = 'teacher'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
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

/// "Student" / "Teacher" choice. The selected card gets a thick coloured border, a tinted fill
/// and a check mark, so it is obvious which one is picked.
class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.sprite, required this.label, required this.selected, required this.onTap});
  final String sprite;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? p.tint(0) : p.paper,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? p.primary : p.border, width: selected ? 3 : 1.5),
            boxShadow: selected
                ? [BoxShadow(color: p.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))]
                : null,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(opacity: selected ? 1 : 0.55, child: Pix(sprite, size: 40)),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: pixel(16, color: selected ? p.ink : p.inkSoft),
                  ),
                ],
              ),
              if (selected)
                Positioned(
                  top: -4,
                  right: -2,
                  child: Container(
                    decoration: BoxDecoration(color: p.primary, shape: BoxShape.circle),
                    padding: const EdgeInsets.all(2),
                    child: Icon(Icons.check_rounded, size: 16, color: p.onPrimary),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
