import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/palettes.dart';
import '../../data/repo.dart';

/// School ID input that checks the code as you type and says what it is:
/// a student ID, a teacher ID, already used, or not found.
class SchoolIdField extends ConsumerStatefulWidget {
  const SchoolIdField({super.key, required this.controller, this.onStatus, this.onSubmitted});
  final TextEditingController controller;

  /// 'student' | 'teacher' | 'taken' | 'invalid' | null (not checked yet).
  final ValueChanged<String?>? onStatus;
  final VoidCallback? onSubmitted;

  @override
  ConsumerState<SchoolIdField> createState() => _SchoolIdFieldState();
}

class _SchoolIdFieldState extends ConsumerState<SchoolIdField> {
  Timer? _debounce;
  String? _status;
  bool _checking = false;

  void _changed(String v) {
    _debounce?.cancel();
    _set(null);
    final code = v.trim();
    if (code.length < 10) return; // STU-XXXXXX / TCH-XXXXXX
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      setState(() => _checking = true);
      try {
        final s = await ref.read(repoProvider).checkSchoolId(code);
        if (mounted && widget.controller.text.trim() == code) _set(s);
      } catch (_) {
        // offline: the server checks again on submit
      } finally {
        if (mounted) setState(() => _checking = false);
      }
    });
  }

  void _set(String? s) {
    if (_status == s) return;
    setState(() => _status = s);
    widget.onStatus?.call(s);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final (String? text, Color? color) = switch (_status) {
      'student' => ('Student ID, ready to use', p.success),
      'teacher' => ('Teacher ID, ready to use', p.success),
      'taken' => ('This ID is already linked to another account', p.danger),
      'invalid' => ('ID not found. Check the ID your school gave you', p.danger),
      _ => (null, null),
    };
    return TextField(
      controller: widget.controller,
      textCapitalization: TextCapitalization.characters,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]')),
        TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
        LengthLimitingTextInputFormatter(16),
      ],
      onChanged: _changed,
      onSubmitted: (_) => widget.onSubmitted?.call(),
      decoration: InputDecoration(
        hintText: 'School ID, e.g. STU-XXXXXX',
        prefixIcon: const Icon(Icons.badge_outlined),
        suffixIcon: _checking
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              )
            : null,
        helperText: text ?? 'Given to you by your school: STU-… for students, TCH-… for teachers',
        helperMaxLines: 2,
        helperStyle: TextStyle(color: color ?? p.inkSoft, fontWeight: color == null ? null : FontWeight.w700),
      ),
    );
  }
}
