/// Build-time configuration, compiled into the app (same method as pyq_mvp).
///
///   flutter run --dart-define-from-file=.env
///   flutter build apk --release --dart-define-from-file=.env
///
/// The `.env` file is NOT bundled into the app (it is not listed under `assets:`).
/// Only public values belong in it: the anon key is protected by RLS. The service-role
/// key and the Groq key never go here; they live in tools/.env (local scripts) and in
/// Supabase Edge Function secrets.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_KEY');
  static const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  /// On once the Groq-backed `ask` Edge Function is deployed.
  static const aiEnabled = bool.fromEnvironment('AI_ENABLED');

  static String? get googleWebClientIdOrNull => googleWebClientId.isEmpty ? null : googleWebClientId;

  /// Keys the app needs that were not provided at build time.
  static List<String> get missingKeys => [
        if (supabaseUrl.isEmpty) 'SUPABASE_URL',
        if (supabaseAnonKey.isEmpty) 'SUPABASE_KEY',
      ];
}
