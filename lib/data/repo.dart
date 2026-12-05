import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import 'local_answerer.dart';
import 'models.dart';

SupabaseClient get sb => Supabase.instance.client;
String get uid => sb.auth.currentUser!.id;

/// All database access lives here, so screens stay simple.
class Repo {
  // ---------- auth ----------
  Future<void> signIn(String email, String password) =>
      sb.auth.signInWithPassword(email: email.trim(), password: password);

  /// Email sign-up. The school ID is claimed by the database at sign-up and decides the role;
  /// the app never sends a role. Returns false if the account still needs email confirmation.
  Future<bool> signUp(String name, String email, String password, String schoolId) async {
    final res = await sb.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': name.trim(), 'school_id': schoolId.trim().toUpperCase()},
    );
    return res.session != null;
  }

  /// 'student' | 'teacher' (free to claim) | 'taken' | 'invalid'. Works before signing in.
  Future<String> checkSchoolId(String code) async =>
      await sb.rpc('check_school_id', params: {'p_code': code.trim().toUpperCase()}) as String;

  /// For a signed-in account that has no school ID yet (e.g. after Google sign-in).
  /// Returns the new role, or 'invalid' | 'taken' | 'already_verified'.
  Future<String> claimSchoolId(String code) async =>
      await sb.rpc('claim_school_id', params: {'p_code': code.trim().toUpperCase()}) as String;

  /// Native Google sign-in: Google gives an ID token, Supabase turns it into a session.
  /// Returns false if the user closed the Google sheet.
  Future<bool> signInWithGoogle() async {
    final webClientId = Env.googleWebClientIdOrNull;
    if (webClientId == null) throw const AuthException('Google sign-in is not set up yet (GOOGLE_WEB_CLIENT_ID).');
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(serverClientId: webClientId);
      _googleReady = true;
    }
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw const AuthException('Google did not return an ID token.');
      await sb.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken);
      return true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      throw AuthException(e.description ?? 'Google sign-in failed (${e.code.name}).');
    }
  }

  static bool _googleReady = false;

  Future<void> signOut() async {
    // Also forget the Google account, so the next person on this phone can pick their own.
    try {
      final webClientId = Env.googleWebClientIdOrNull;
      if (!_googleReady && webClientId != null) {
        await GoogleSignIn.instance.initialize(serverClientId: webClientId);
        _googleReady = true;
      }
      if (_googleReady) await GoogleSignIn.instance.signOut();
    } catch (_) {
      // not signed in with Google: nothing to forget
    }
    await sb.auth.signOut();
  }

  // ---------- profile ----------
  Future<Profile?> profile() async {
    if (sb.auth.currentUser == null) return null;
    final row = await sb.from('profiles').select().eq('id', uid).maybeSingle();
    return row == null ? null : Profile(row);
  }

  Future<void> updateProfile(Json patch) => sb.from('profiles').update(patch).eq('id', uid);

  Future<void> awardXp(int amount) => sb.rpc('award_xp', params: {'p_amount': amount});

  // ---------- library ----------
  Future<List<Book>> books() async =>
      (await sb.from('books').select().order('sort_order', ascending: true)).map(Book.new).toList();

  Future<List<Chapter>> chapters(String bookId) async =>
      (await sb
              .from('chapters')
              .select('*, topics(id, book_id, chapter_id, number, sort_order, title, summary, est_minutes)')
              .eq('book_id', bookId)
              .order('number', ascending: true))
          .map(Chapter.new)
          .toList();

  Future<Topic> topic(String id) async => Topic(await sb.from('topics').select().eq('id', id).single());

  Future<List<Question>> questions(String topicId) async =>
      (await sb.from('questions').select().eq('topic_id', topicId).order('sort_order', ascending: true))
          .map(Question.new)
          .toList();

  Future<Set<String>> doneTopics() async =>
      (await sb.from('topic_progress').select('topic_id').eq('user_id', uid).eq('status', 'done'))
          .map((r) => r['topic_id'] as String)
          .toSet();

  /// This user's current status for a topic, straight from the database (not a cache).
  Future<String?> topicStatus(String topicId) async =>
      (await sb
              .from('topic_progress')
              .select('status')
              .eq('user_id', uid)
              .eq('topic_id', topicId)
              .maybeSingle())?['status']
          as String?;

  /// Marks a topic as being read, unless it's already finished.
  Future<void> markReading(String topicId) async {
    if (await topicStatus(topicId) == 'done') return;
    await markTopic(topicId, 'reading');
  }

  Future<void> markTopic(String topicId, String status) => sb.from('topic_progress').upsert({
    'user_id': uid,
    'topic_id': topicId,
    'status': status,
    'updated_at': DateTime.now().toIso8601String(),
  });

  /// Most recently opened, unfinished topic (for "continue reading").
  Future<Json?> continueReading() async {
    final rows = await sb
        .from('topic_progress')
        .select('topic_id, status, topics(id, number, title, est_minutes, books(title, cover_emoji, color))')
        .eq('user_id', uid)
        .eq('status', 'reading')
        .order('updated_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : rows.first;
  }

  /// True if this user already answered [questionId] correctly once (XP is only paid the first time).
  Future<bool> answeredRightBefore(String questionId) async =>
      (await sb
              .from('quiz_attempts')
              .select('id')
              .eq('user_id', uid)
              .eq('question_id', questionId)
              .eq('is_correct', true)
              .limit(1))
          .isNotEmpty;

  Future<void> recordAttempt(Question q, String given, bool correct) => sb.from('quiz_attempts').insert({
    'user_id': uid,
    'question_id': q.id,
    'book_id': q.bookId,
    'chapter_id': q.chapterId,
    'given': given,
    'is_correct': correct,
  });

  Future<({int attempts, int correct})> quizStats() async {
    final rows = await sb.from('quiz_attempts').select('is_correct').eq('user_id', uid);
    return (attempts: rows.length, correct: rows.where((r) => r['is_correct'] == true).length);
  }

  // ---------- quest log ----------
  Future<List<StudyTask>> todayTasks() async =>
      (await sb
              .from('study_tasks')
              .select()
              .eq('user_id', uid)
              .eq('due_on', _today())
              .order('created_at', ascending: true))
          .map(StudyTask.new)
          .toList();

  Future<void> addTask(String title) =>
      sb.from('study_tasks').insert({'user_id': uid, 'title': title.trim(), 'due_on': _today()});

  Future<void> toggleTask(StudyTask t) => sb.from('study_tasks').update({'done': !t.done}).eq('id', t.id);

  Future<void> deleteTask(String id) => sb.from('study_tasks').delete().eq('id', id);

  String _today() => DateTime.now().toIso8601String().substring(0, 10);

  // ---------- chats ----------
  Future<List<Chat>> chats() async =>
      (await sb
              .from('chats')
              .select('*, books(title, cover_emoji, color)')
              .eq('user_id', uid)
              .order('updated_at', ascending: false))
          .map(Chat.new)
          .toList();

  Future<Chat> chat(String id) async =>
      Chat(await sb.from('chats').select('*, books(title, cover_emoji, color)').eq('id', id).single());

  /// A chat to start asking in. Reuses this book's newest chat if nothing was asked in it yet,
  /// so tapping "Ask" again (or twice) doesn't pile up empty "New chat" entries.
  Future<Chat> newChat(String bookId) {
    final key = '$uid/$bookId';
    return _newChatInFlight[key] ??= _newChat(bookId).whenComplete(() {
      // A block body on purpose: returning the removed future here would make this future wait on itself.
      _newChatInFlight.remove(key);
    });
  }

  static final _newChatInFlight = <String, Future<Chat>>{};

  Future<Chat> _newChat(String bookId) async {
    final rows = await sb
        .from('chats')
        .select('*, books(title, cover_emoji, color), messages(count)')
        .eq('user_id', uid)
        .eq('book_id', bookId)
        .order('created_at', ascending: false)
        .limit(1);
    if (rows.isNotEmpty) {
      final n = (rows.first['messages'] as List?)?.firstOrNull?['count'] as int? ?? 0;
      if (n == 0) return Chat(rows.first);
    }
    return Chat(
      await sb
          .from('chats')
          .insert({'user_id': uid, 'book_id': bookId})
          .select('*, books(title, cover_emoji, color)')
          .single(),
    );
  }

  Future<void> renameChat(String id, String title) => sb.from('chats').update({'title': title}).eq('id', id);

  Future<void> deleteChat(String id) => sb.from('chats').delete().eq('id', id);

  Future<List<Message>> messages(String chatId) async =>
      (await sb.from('messages').select().eq('chat_id', chatId).order('id', ascending: true)).map(Message.new).toList();

  Future<List<Source>> searchBook(String bookId, String query, {int limit = 4}) async {
    final rows = await sb.rpc('search_passages', params: {'p_book': bookId, 'p_query': query, 'p_limit': limit});
    return (rows as List).map((r) => Source(Map<String, dynamic>.from(r))).toList();
  }

  final _glossary = <String, List<({String term, String definition, String topic})>>{};

  /// Every key term of a book (cached), for the offline answerer.
  Future<List<({String term, String definition, String topic})>> glossary(String bookId) async {
    if (_glossary[bookId] case final g?) return g;
    final rows = await sb.from('topics').select('title, key_terms').eq('book_id', bookId);
    return _glossary[bookId] = [
      for (final r in rows)
        for (final k in (r['key_terms'] as List? ?? []))
          (term: '${k['term']}', definition: '${k['definition']}', topic: '${r['title']}'),
    ];
  }

  /// Ask a question in a chat. Returns true if the AI answered, false if the offline helper did.
  ///
  /// 1. AI on: the `ask` Edge Function (Gemini → Gemma fallbacks) answers from the book passages
  ///    and saves both messages.
  /// 2. If the function fails or times out (or AI is off), [LocalAnswerer] builds an answer
  ///    from the best sentences of the matching passages.
  Future<bool> ask(Chat chat, String question, List<Message> history) async {
    if (Env.aiEnabled) {
      try {
        await sb.functions
            .invoke('ask', body: {'chat_id': chat.id, 'question': question})
            .timeout(const Duration(seconds: 30));
        return true;
      } catch (_) {
        // fall through to the offline helper
      }
    }

    final lastQ = history.lastWhere((m) => m.isUser, orElse: () => Message({'role': 'user', 'content': ''})).content;
    var hits = await searchBook(chat.bookId, question, limit: 6);
    if (lastQ.isNotEmpty && (hits.isEmpty || question.split(' ').length < 6)) {
      final more = await searchBook(chat.bookId, '$question $lastQ', limit: 6);
      final seen = hits.map((h) => h.chunkId).toSet();
      hits = [...hits, ...more.where((h) => !seen.contains(h.chunkId))];
    }
    // Fix typos against the book's own words ("mitocondria" -> "mitochondria") so the
    // offline helper matches sentences too. The passage search already does this in the database.
    var fixed = question;
    try {
      fixed = await sb.rpc('fix_spelling', params: {'p_book': chat.bookId, 'p_query': question}) as String;
    } catch (_) {
      // older database without fix_spelling: use the question as typed
    }
    final local = LocalAnswerer.answer(
      question: fixed,
      passages: hits.map((h) => h.m).toList(),
      glossary: await glossary(chat.bookId),
      previousQuestion: lastQ,
    );
    final used = [
      for (final i in local.usedPassages)
        if (i < hits.length) hits[i],
    ];
    final top = used.firstOrNull ?? hits.firstOrNull;

    final base = {
      'chat_id': chat.id,
      'user_id': uid,
      'book_id': chat.bookId,
      'chapter_id': top?.m['chapter_id'],
      'topic_id': top?.topicId,
    };
    final answer = local.text == null
        ? "The book doesn't seem to cover that. Try different words, or ask about something from its chapters."
        : '${local.text}\n\n_From ${top?.topicTitle ?? 'the book'} (${top?.label ?? ''}) · quick answer by the offline helper_';
    await sb.from('messages').insert([
      {...base, 'role': 'user', 'content': question, 'sources': []},
      {
        ...base,
        'role': 'assistant',
        'content': answer,
        'sources': (used.isEmpty ? hits.take(2) : used).take(3).map((h) => h.m).toList(),
      },
    ]);

    if (history.isEmpty) {
      final t = question.length > 40 ? '${question.substring(0, 40).trim()}…' : question;
      await renameChat(chat.id, t);
    }
    return false;
  }

  // ---------- teacher dashboard ----------
  Future<Json> dashOverview() async => Map<String, dynamic>.from((await sb.rpc('dash_overview') as List).first);
  Future<List<Json>> dashPerBook() async => List<Json>.from(await sb.rpc('dash_questions_per_book'));
  Future<List<Json>> dashPerChapter(String bookId) async =>
      List<Json>.from(await sb.rpc('dash_questions_per_chapter', params: {'p_book': bookId}));
  Future<List<Json>> dashActivity() async => List<Json>.from(await sb.rpc('dash_activity', params: {'p_days': 14}));
  Future<List<Json>> dashTopStudents() async => List<Json>.from(await sb.rpc('dash_top_students'));
  Future<List<Json>> dashRecent() async =>
      List<Json>.from(await sb.rpc('dash_recent_questions', params: {'p_limit': 20}));
}

final repoProvider = Provider((ref) => Repo());

// ---------- providers ----------
final authProvider = StreamProvider<AuthState>((ref) => sb.auth.onAuthStateChange);

/// The signed-in user's id. Everything that belongs to one user watches this, so signing out and
/// in as someone else reloads it instead of showing the previous account's cached data.
final userIdProvider = Provider<String?>((ref) {
  ref.watch(authProvider);
  return sb.auth.currentUser?.id;
});

final profileProvider = FutureProvider<Profile?>((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).profile();
});

final booksProvider = FutureProvider((ref) => ref.read(repoProvider).books());
final chaptersProvider = FutureProvider.family<List<Chapter>, String>((ref, id) => ref.read(repoProvider).chapters(id));
final topicProvider = FutureProvider.family<Topic, String>((ref, id) => ref.read(repoProvider).topic(id));
final questionsProvider = FutureProvider.family<List<Question>, String>(
  (ref, id) => ref.read(repoProvider).questions(id),
);
final doneTopicsProvider = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).doneTopics();
});
final continueProvider = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).continueReading();
});
final quizStatsProvider = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).quizStats();
});
final tasksProvider = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).todayTasks();
});
final chatsProvider = FutureProvider((ref) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).chats();
});
final chatProvider = FutureProvider.autoDispose.family<Chat, String>((ref, id) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).chat(id);
});
final messagesProvider = FutureProvider.autoDispose.family<List<Message>, String>((ref, id) {
  ref.watch(userIdProvider);
  return ref.read(repoProvider).messages(id);
});
