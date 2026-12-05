# BookSage: project documentation

BookSage is a study app for high-school students, built with Flutter and Supabase. A student picks a textbook and asks questions in plain language. Answers come only from that book, and each one cites the chapter, section and page it came from. Teachers use the same library and chat, and also get a dashboard with graphs of what their students ask.

- **Source code:** https://github.com/LostRunes/booksage
- **App:** Android APK, release build
- **Test accounts:** [TEST_ACCOUNTS.md](TEST_ACCOUNTS.md)
- **How to use the app:** [USER_GUIDE.md](USER_GUIDE.md)

---

## 1. Requirements and how they are met

| Requirement | How BookSage does it |
|---|---|
| Flutter app with a Supabase backend | Flutter 3.38 with Riverpod and go_router. Supabase provides Auth, Postgres, row-level security, RPCs and one Edge Function. |
| Books chunked and stored in Supabase | Three OpenStax textbooks, 3 chapters each, are stored as chapters, topics and 1,127 passages, with page numbers and a full-text index ([section 5](#5-books-and-retrieval)). |
| Groq for the AI part | Groq is the first choice, through the `ask` Edge Function. Groq only words the answer: the facts come from passages retrieved from the database. |
| Student and teacher logins | Email/password or Google sign-in. The role comes from a school ID (`STU-…` or `TCH-…`) that the database checks, so the app never sends a role ([section 6](#6-accounts-roles-and-security)). |
| Ask any question in natural language and get a proper answer | The question is spell-corrected against the book's own words, the best passages are found, and the AI answers only from them. Source chips under each answer open the exact passage. |
| History section | The Ask Sage tab lists every chat, newest first. Chats can be reopened, renamed (long-press) and deleted (swipe). |
| Short-term memory, still working after 20+ messages | Each question is sent with the last 10 messages and a rolling summary of everything older. The summary is refreshed every 10 messages ([section 4](#4-short-term-memory)). |
| Multiple chats (bonus) | As many chats per book as the student wants. |
| Teacher: same search plus a dashboard with graphs | Teachers have Library and Ask Sage, plus a dashboard: questions per book, questions per chapter, the last 14 days, the most curious students and the latest questions. Every question opens its chat read-only ([section 7](#7-teacher-dashboard)). |
| APK, no Play Store | Release APK, built with `flutter build apk --release`. |

**Beyond the brief:**
- Reading view for each topic, with key terms and a 5-question quiz.
- XP, levels, a study streak and a daily quest log.
- Five themes in a pixel-art style, and an animated splash screen.
- A guided first-run tour.
- An offline answerer, so the app still answers when every AI service is down.

---

## 2. Architecture

```
Flutter app (Riverpod, go_router)
   │  supabase_flutter: auth, tables, RPCs, function calls
   ▼
Supabase
   ├── Auth: email/password and Google
   ├── Postgres
   │     books · chapters · topics · chunks (full-text index) · questions · book_vocab
   │     profiles · school_ids · chats · messages · quiz_attempts · topic_progress · study_tasks
   │     Row-level security on every table
   │     RPCs: search_passages, fix_spelling, claim_school_id, award_xp, dash_* (teachers only)
   └── Edge Function "ask" (Deno, TypeScript)
         holds the AI keys as Supabase secrets, never in the APK
         ├─► Groq:   gpt-oss-120b → qwen3.8-27b → gpt-oss-20b
         └─► Google: Gemini Flash Lite → Gemma 4   (only if Groq fails)
```

**Code layout**

| Path | Contents |
|---|---|
| `lib/features/` | Screens: `auth`, `home`, `library` (books, topics, quizzes), `chat`, `dashboard`, `profile`, `shell` (bottom bar), `tour`, `splash` |
| `lib/data/repo.dart` | Every Supabase call, and the Riverpod providers built on them |
| `lib/data/models.dart` | Typed wrappers over the database rows |
| `lib/data/local_answerer.dart` | The offline answerer |
| `lib/ui/`, `lib/core/` | Shared widgets, pixel-art sprites, themes, config |
| `supabase/migrations/001–005` | Schema, security, search, school IDs, dashboard and XP rules |
| `supabase/functions/ask/` | The AI Edge Function |
| `tools/` | Scripts that seed books, demo users and demo activity, and deploy the function |
| `test/` | Unit tests for the offline answerer |

**State management.** Riverpod providers read from Supabase. Every per-user provider depends on the signed-in user's ID. When someone signs out and another account signs in on the same phone, all their data reloads, so nothing from the previous account is shown.

---

## 3. How a question is answered

1. The app sends `{chat_id, question}` to the `ask` Edge Function with the user's session token.
2. The function checks the token and loads the chat. It refuses a chat that doesn't belong to the user.
3. It loads the last 10 messages and the chat's rolling summary.
4. **Retrieval:**
   - `search_passages` corrects spelling against the book's vocabulary ("mitocondria" → "mitochondria").
   - It then runs a Postgres full-text search inside that book only and returns the top 6 passages.
   - For questions about a whole chapter ("summarise chapter 5", "first chapter"), the function also adds the chapter's outline: every section's summary, learning objectives and key terms.
5. **Answering:**
   - The AI gets the passages, the summary and the recent messages.
   - The system prompt says to answer only from the passages, say so when the book doesn't cover something, and stay at a high-school level.
   - Questions about the chat itself ("what did I ask first?") are answered from the conversation.
6. **Model fallback:**
   - The models are tried in order until one answers. Each gets 10 seconds.
   - No new model is started after 18 seconds, so the reply arrives before the app's 30-second limit.
7. The question and answer are saved together with their sources (chapter, section, page).
8. On the chat's first question, the AI writes a short title for it. Every 10 messages, it updates the summary.
9. The app shows the answer, with source chips that open the exact passage.

**If every model fails** (for example, no network to the AI services or rate limits), the function returns an error and saves nothing. The app then answers with its own offline answerer:
- It scores the book's sentences against the question, with stemming and key-term matching.
- It quotes the best ones and labels the answer *quick answer by the offline helper*.
- It still cites its source and refuses off-topic questions.

---

## 4. Short-term memory

The brief asked that a chat still answers properly after 20 or more messages. Sending the whole chat each time would grow without limit, so memory has two layers:

| Layer | What it holds | When it's updated |
|---|---|---|
| Recent messages | The last 10 messages, word for word | Every question |
| Rolling summary (`chats.summary`) | Under 120 words: the student's name and first question, topics covered, what was explained, open questions | Every 10 messages, after the answer is sent, so it doesn't slow the reply |

Follow-ups like "why?", "explain that again" or "ask me questions on it" work, because the recent messages give the context. Facts from early in a long chat, like the student's name or first topic, come from the summary.

**Tested:** in a test chat of more than 10 questions, the summary was rewritten after message 10 and again after message 20, and questions about details from the start of the chat were still answered correctly at the end.

---

## 5. Books and retrieval

Open textbooks by **OpenStax, Rice University, licensed CC BY 4.0**:

| Book | Chapters | Passages | Quiz questions |
|---|---|---|---|
| Biology 2e | 4 Cell Structure · 5 Plasma Membranes · 6 Metabolism | 284 | 75 |
| U.S. History | 5 Imperial Reforms and Colonial Protests · 6 War for Independence · 7 Creating Republican Governments | 315 | 65 |
| American Government 3e | 2 The Constitution · 3 Federalism · 4 Civil Liberties | 528 | 70 |

- **How the books are split:** each book is split into chapters, then topics (book sections such as 4.2), then passages. Every passage keeps its chapter, topic and page. `tools/seed_books.py` loads them from `content/*.json`.
- **Why full-text search, not vector embeddings:**
  - The questions are about specific textbook terms, and Postgres full-text search with weighted ranking (`ts_rank_cd`) finds the right passages for them.
  - It needs no embedding model or extra API key.
  - It is fast, and the same query is easy to inspect and debug.
  - Spelling mistakes are handled before the search: `fix_spelling` replaces each unknown word with the closest word from that book (`pg_trgm` trigram similarity). It compares only against the book's own vocabulary, so it can't introduce unrelated terms.
- **Fallback search:** if the strict query finds nothing, the search is retried matching any of the question's words.

---

## 6. Accounts, roles and security

- **Role from a school ID.** Email addresses can't show whether someone is a student or a teacher. So every account claims a school ID, and the database sets the role from its prefix (`STU-` or `TCH-`).
  - Each ID can belong to only one account.
  - A trigger stops anyone from changing their own role.
  - After a first Google sign-in, the account has no role and can't use the app until it claims a valid ID.
  - The Student/Teacher tabs on the login screen only change the wording. The school ID decides the role.
- **Row-level security:**
  - Students can read and write only their own chats, messages, progress and tasks.
  - Teachers can also read student activity, but can't change it.
  - Dashboard RPCs refuse anyone who isn't a teacher, and they count only student accounts.
- **XP can't be set from the app:**
  - XP, streak and last-active date change only through the `award_xp` function. A trigger reverts any other attempt.
  - `award_xp` pays at most 20 XP a call and 300 XP a day, so the leaderboard can't be inflated by calling the API directly.
- **Keys:**
  - The APK contains only public values: the Supabase URL, the anon key and the Google client ID.
  - The Groq and Gemini keys live in Supabase secrets and are used only inside the Edge Function.
  - The service-role key is used only by local seeding scripts and is never committed.

---

## 7. Teacher dashboard

The dashboard comes from five Postgres functions. Each function checks that the caller is a teacher and counts only student accounts.

| Card | Shows |
|---|---|
| Class at a glance | Total questions, active students, chats and quiz accuracy |
| Questions per book | A bar for each book, with its number of questions and students |
| Questions per chapter | Bar chart for the book you pick: which chapters students ask about most |
| Last 14 days | Line chart of questions per day |
| Most curious students | Students who ask the most, with their XP and favourite book |
| Recent questions | The latest questions, with student, book and chapter. Tap one to read the whole chat (read-only). |

Pull down to refresh. Teachers can also use the Library and Ask Sage like students. Their own questions don't appear on the dashboard.

---

## 8. Testing

- **Unit tests:** `flutter test` runs 5 tests on the offline answerer. They cover:
  - picking the best sentence
  - key terms first
  - follow-ups
  - refusing off-topic questions
  - stemming
- **Static analysis:** `flutter analyze` reports no issues.
- **End-to-end checks against the live backend:**
  - the 20+ message memory test from section 4
  - the chat title being ready together with the first answer
  - creating a chat, and a second tap reusing the same empty chat instead of making another
- **On a real Android phone:** sign-in, the role tabs, the splash screen, the tour, chat creation, quizzes, topics, quests and the dashboard.
- **Code review:** two independent reviews of the code. The issues they found were fixed before this build. The ones left are listed in section 9.

---

## 9. Known limitations

- **XP is awarded by the app.** The app calls `award_xp` after a quiz answer, a finished topic or a quest. The database caps the amount, but the cleaner design is for the server to work out the XP from the event itself.
- **Rare double answer:** if the AI takes over 30 seconds, the app shows its offline answer. The late AI answer is also saved, so the chat can show both.
- **Two questions sent at the same moment in one chat** can skip one summary update. The next one still happens.
- **Theme is saved per phone,** not per account.
- **Google sign-in is in Google's testing mode,** so only approved Google accounts can use it. Email sign-up works for everyone.
- **Three chapters per book.** The app is built for whole books; only the content loaded is limited.

---

## 10. Running it yourself

`.env` in the project root holds only public values (Supabase URL and anon key, Google web client ID). See `.env.example`. Server keys go in `tools/.env`, which is gitignored.

```bash
# 1. Database: run supabase/migrations/001 to 005, in order, in the Supabase SQL Editor
# 2. Content and demo accounts
python tools/create_dev_users.py
python tools/seed_books.py
python tools/seed_demo_activity.py   # optional: activity for the teacher dashboard
# 3. AI function: sets the Groq and Gemini secrets, then deploys
powershell tools/deploy_ai.ps1
# 4. Run or build
flutter run --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env
```
