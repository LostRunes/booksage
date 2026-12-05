import '../ui/pixel_art.dart';

typedef Json = Map<String, dynamic>;

class Profile {
  Profile(this.m);
  final Json m;
  String get id => m['id'];
  String get name => m['full_name'] ?? 'Learner';
  String get firstName => name.split(' ').first;
  String get role => m['role'] ?? 'pending';
  bool get isTeacher => role == 'teacher';

  /// Signed in but no school ID claimed yet (e.g. right after Google sign-in).
  bool get isPending => role == 'pending';
  String? get schoolId => m['school_id'];
  String? get school => m['school'];

  /// Pixel-art avatar sprite name.
  String get avatar => avatarSprite(m['avatar_emoji']);
  int get xp => m['xp'] ?? 0;

  /// The stored streak only changes when XP is earned, so a missed day is applied here:
  /// if the last study day was before yesterday, the streak is broken. (Dates are UTC, like the server's.)
  int get streak {
    final last = DateTime.tryParse('${m['last_active']}');
    if (last == null) return 0;
    final now = DateTime.now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    final gap = today.difference(DateTime.utc(last.year, last.month, last.day)).inDays;
    return gap > 1 ? 0 : (m['streak'] ?? 0);
  }

  int get level => 1 + xp ~/ 100;
  double get levelProgress => (xp % 100) / 100;
  String? get examName => m['exam_name'];
  DateTime? get examDate => m['exam_date'] == null ? null : DateTime.parse(m['exam_date']);
}

class Book {
  Book(this.m);
  final Json m;
  String get id => m['id'];
  String get title => m['title'];
  String get subject => m['subject'] ?? '';
  String get authors => m['authors'] ?? '';
  String get publisher => m['publisher'] ?? '';
  String get license => m['license'] ?? '';
  String get sourceUrl => m['source_url'] ?? '';
  String get description => m['description'] ?? '';

  /// Pixel-art cover sprite name.
  String get cover => bookSprite(m['cover_emoji']);
  String? get color => m['color'];
  String get gradeBand => m['grade_band'] ?? '';
}

class Chapter {
  Chapter(this.m)
    : topics = ((m['topics'] as List?) ?? []).map((t) => Topic(t)).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  final Json m;
  final List<Topic> topics;
  String get id => m['id'];
  int get number => m['number'];
  String get title => m['title'];
  String get summary => m['summary'] ?? '';
}

class Topic {
  Topic(this.m);
  final Json m;
  String get id => m['id'];
  String get bookId => m['book_id'];
  String get chapterId => m['chapter_id'];
  String get number => m['number'];
  int get sortOrder => m['sort_order'] ?? 0;
  String get title => m['title'];
  String get summary => m['summary'] ?? '';
  int get minutes => m['est_minutes'] ?? 10;
  String get content => m['content'] ?? '';
  String? get sourceUrl => m['source_url'];
  List<String> get objectives => ((m['learning_objectives'] as List?) ?? []).cast<String>();
  List<({String term, String definition})> get keyTerms =>
      ((m['key_terms'] as List?) ?? []).map((k) => (term: '${k['term']}', definition: '${k['definition']}')).toList();
}

class Question {
  Question(this.m);
  final Json m;
  String get id => m['id'];
  String get bookId => m['book_id'];
  String get chapterId => m['chapter_id'];
  String get kind => m['kind'];
  String get prompt => m['prompt'];
  List<String> get options => ((m['options'] as List?) ?? []).map((e) => '$e').toList();
  String get answer => m['answer'];
  String get explanation => m['explanation'] ?? '';
  int get difficulty => m['difficulty'] ?? 1;
}

class Chat {
  Chat(this.m);
  final Json m;
  String get id => m['id'];
  String get userId => m['user_id'];
  String get bookId => m['book_id'];
  String get title => m['title'] ?? 'New chat';
  DateTime get updatedAt => DateTime.parse(m['updated_at']).toLocal();
  Json? get book => m['books'];
}

class Source {
  Source(this.m);
  final Json m;
  int get chunkId => m['chunk_id'];
  String get label => 'Ch. ${m['chapter_number']} · ${m['topic_number']} · p. ${m['page']}';
  String get topicTitle => m['topic_title'] ?? '';
  String get chapterTitle => m['chapter_title'] ?? '';
  String get content => m['content'] ?? '';
  String? get topicId => m['topic_id'];
}

class Message {
  Message(this.m);
  final Json m;
  int get id => m['id'] ?? 0;
  bool get isUser => m['role'] == 'user';
  String get content => m['content'];
  List<Source> get sources => ((m['sources'] as List?) ?? []).map((s) => Source(s)).toList();
  DateTime get createdAt => DateTime.tryParse(m['created_at'] ?? '')?.toLocal() ?? DateTime.now();
}

class StudyTask {
  StudyTask(this.m);
  final Json m;
  String get id => m['id'];
  String get title => m['title'];
  bool get done => m['done'] ?? false;
  int get minutes => m['minutes'] ?? 30;
}
