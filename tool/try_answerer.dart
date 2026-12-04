// Dev tool: try the offline answerer on real book data.
// dart run tool/try_answerer.dart   (reads SUPABASE_URL / SUPABASE_KEY from .env)
import 'dart:convert';
import 'dart:io';

import 'package:booksage/data/local_answerer.dart';

late String url, key;
String? token;

Future<dynamic> api(String method, String path, [Object? body]) async {
  final req = await HttpClient().openUrl(method, Uri.parse('$url$path'));
  req.headers
    ..set('apikey', key)
    ..set('Authorization', 'Bearer ${token ?? key}')
    ..contentType = ContentType.json;
  if (body != null) req.write(jsonEncode(body));
  return jsonDecode(await (await req.close()).transform(utf8.decoder).join());
}

Future<void> main() async {
  final env = {
    for (final l in File('.env').readAsLinesSync())
      if (l.contains('=')) l.substring(0, l.indexOf('=')): l.substring(l.indexOf('=') + 1),
  };
  url = env['SUPABASE_URL']!;
  key = env['SUPABASE_KEY']!;
  final login = await api('POST', '/auth/v1/token?grant_type=password', {
    'email': 'student@booksage.demo',
    'password': 'BookSage#2026',
  });
  token = login['access_token'];
  final books = {for (final b in await api('GET', '/rest/v1/books?select=id,slug')) b['slug']: b['id']};

  final cases = [
    ('biology-2e', 'What is the function of the cell membrane?', ''),
    ('biology-2e', 'What is ATP?', ''),
    ('biology-2e', 'why is it important?', 'What is ATP?'),
    ('us-history', 'Why did the colonists protest the Stamp Act?', ''),
    ('us-history', 'When did the Battle of Saratoga happen?', ''),
    ('american-government', 'What is federalism?', ''),
    ('american-government', 'What does the First Amendment protect?', ''),
    ('american-government', 'Who won the 2022 World Cup?', ''),
  ];
  for (final (slug, q, prev) in cases) {
    final hits = List<Map<String, dynamic>>.from(
      await api('POST', '/rest/v1/rpc/search_passages', {
        'p_book': books[slug],
        'p_query': prev.isEmpty ? q : '$q $prev',
        'p_limit': 6,
      }),
    );
    final topics = await api('GET', '/rest/v1/topics?select=title,key_terms&book_id=eq.${books[slug]}');
    final glossary = [
      for (final t in topics)
        for (final k in t['key_terms'] as List)
          (term: '${k['term']}', definition: '${k['definition']}', topic: '${t['title']}'),
    ];
    final a = LocalAnswerer.answer(question: q, passages: hits, glossary: glossary, previousQuestion: prev);
    stdout.writeln('\n### $q${prev.isEmpty ? '' : '  (after: $prev)'}\n${a.text ?? "→ not covered"}');
  }
}
