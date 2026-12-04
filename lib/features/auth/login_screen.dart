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
  String? _idStatus;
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
                              onStatus: (s) => setState(() => _idStatus = s),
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
                                        ? (_idStatus == 'teacher' ? 'Create teacher account' : 'Create account')
                                        : 'Start studying',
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
