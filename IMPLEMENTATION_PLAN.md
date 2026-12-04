# BookSage implementation plan

Target: working APK, public repo and a demo video of 5 minutes at most, emailed on **Fri 4 Dec 2026**. Their deadline is Sat 5 Dec.
Estimated total: **10 to 12 hours** of focused work. Do the phases in order: each one ends in something that works.

---

## Phase 0: Accounts and keys (20 min)

- [ ] **Groq:** create a free API key at console.groq.com.
- [ ] **Supabase:** create a new free project, e.g. `booksage`. Note:
  - Project URL and **anon key** (these go in the app)
  - **service_role key** (only for the ingest script; never put it in the app)
  - Account → **Access Tokens** → create one (for `npx supabase` CLI deploys)
- [ ] Supabase → Database → Extensions → enable **vector**.
- [ ] Supabase → Auth → Providers → Email: turn **off** "Confirm email", so demo accounts work instantly.
- [ ] `flutter create booksage --org com.yogisha --platforms android` inside this folder, keeping these two docs.

## Phase 1: Database (1 hour)

File: `supabase/migrations/001_init.sql`

```sql
create extension if not exists vector;

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  full_name text not null,
  role text not null check (role in ('student','teacher')),
  created_at timestamptz default now()
);

create table books (
  id uuid primary key default gen_random_uuid(),
  title text not null, author text, cover_url text, pages int
);

create table chunks (
  id bigserial primary key,
  book_id uuid references books on delete cascade,
  chapter text, page int, content text not null,
  embedding vector(384)
);
create index on chunks using hnsw (embedding vector_cosine_ops);

create table chats (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references profiles on delete cascade,
  book_id uuid references books,
  title text default 'New chat',
  summary text default '',          -- rolling short-term memory
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table messages (
  id bigserial primary key,
  chat_id uuid references chats on delete cascade,
  role text check (role in ('user','assistant')),
  content text not null,
  chapter text,                     -- chapter the question was about (for the dashboard)
  sources jsonb default '[]',       -- [{chapter, page, snippet}]
  created_at timestamptz default now()
);
```

Also in this migration:
- [ ] **Signup trigger:** on `auth.users` insert, create a `profiles` row from `raw_user_meta_data->>'full_name'` and `->>'role'`.
- [ ] Helper `is_teacher()`, a `security definer` function returning whether the current user's role is teacher.
- [ ] **RLS:**
  - `profiles`: users read their own row; teachers read all.
  - `books`, `chunks`: any signed-in user can read.
  - `chats`, `messages`: students read and write only their own chats; teachers can read all.
- [ ] `match_chunks(query_embedding vector(384), p_book uuid, match_count int)` returns content, chapter, page and similarity, ordered by `embedding <=> query_embedding`.
- [ ] Dashboard RPCs (teacher-only, check `is_teacher()`):
  - `dash_questions_per_book()`: book title, question count, distinct students
  - `dash_questions_per_chapter(p_book)`: chapter, count
  - `dash_activity(days int)`: date, count (last 14 days)
  - `dash_top_students()`: name, questions, favourite book
  - `dash_recent_questions(limit)`: student, book, chapter, question, time

## Phase 2: Load the books (1.5 hours)

File: `scripts/ingest.py` (Python is fastest here).

- [ ] Get the two texts. Faraday's *Chemical History of a Candle* is already at `books/faraday_chemical_history_of_a_candle.txt`. Download Einstein's *Relativity* from Gutenberg as plain text.
- [ ] Strip the Gutenberg header and footer (`*** START OF` … `*** END OF`).
- [ ] Split by chapter headings (regex for `LECTURE I`, `CHAPTER`, roman numerals).
- [ ] Fake page numbers: about 350 words = 1 page, so each chunk gets a page.
- [ ] Chunk: about 800 characters with 150 overlap; don't cut sentences in half.
- [ ] Embed with the deployed `embed` edge function (gte-small) in batches of 32, then insert into `chunks` with the service_role key.
- [ ] Check in SQL: `select book_id, count(*) from chunks group by 1;`. Expect about 250 to 350 chunks per book.

## Phase 3: Edge Functions (2 hours)

`supabase/functions/embed/index.ts`: used by ingest; service role only.

```ts
const session = new Supabase.ai.Session('gte-small');
const vec = await session.run(text, { mean_pool: true, normalize: true }); // 384 numbers
```

`supabase/functions/ask/index.ts`. Input `{ chat_id, question }`:

1. Create a Supabase client with the caller's `Authorization` header; reject if there's no user.
2. Load the chat (book_id, summary) and its **last 10 messages**.
3. **Condense:** if there's history, ask Groq to rewrite the question as a standalone one (short prompt, `llama-3.1-8b-instant`, temperature 0).
4. Embed the standalone question with gte-small, then `match_chunks(book, 5)`.
5. **Answer** with Groq `llama-3.3-70b-versatile`, temperature 0.3. The system prompt says:
   - Answer only from the passages, in simple words for a student.
   - Mention the chapter.
   - If the passages don't contain the answer, say "This book doesn't cover that."
   - Messages: the system prompt, the summary of earlier conversation, the last 10 messages, then the passages plus the question.
6. Save the user message (with `chapter` = the chapter of the top passage) and the assistant message (with `sources`).
7. If the chat now has a multiple of 10 messages, ask Groq to update `chats.summary` (keep it under 150 words).
8. If it's the first question, set `chats.title` to a 4 to 6 word title.
9. Return `{ answer, sources }`.

Deploy: `npx supabase secrets set GROQ_API_KEY=...`, then `npx supabase functions deploy ask` (JWT verification on) and `embed`.
Test with curl before touching Flutter.

## Phase 4: Flutter app (4 hours)

Packages: `supabase_flutter`, `flutter_riverpod` (or Provider), `go_router`, `fl_chart`, `flutter_markdown`, `intl`.

Config: `--dart-define=SUPABASE_URL` / `SUPABASE_ANON_KEY` read with `String.fromEnvironment`. If they're missing, show a clear error screen.

Screens:
- [ ] **Auth:** sign in / sign up (name, email, password, **role toggle: Student / Teacher**). Route by role after login.
- [ ] **Home (student):** book cards (title, author, chapters), "New chat" on each.
- [ ] **History:** list of chats (title, book, last updated). Swipe to delete, long-press to rename. This covers the **multiple chats** bonus.
- [ ] **Chat:**
  - Message bubbles with markdown, and a typing indicator while waiting.
  - **Source chips** under each answer (Ch. 3 · p. 41); tap to see the passage in a bottom sheet.
  - Suggested starter questions for an empty chat.
- [ ] **Teacher shell:** bottom nav with **Ask** (same chat screens) and **Dashboard**.
- [ ] **Dashboard (fl_chart):**
  - Stat cards: total questions, active students, most-asked book.
  - **Pie or bar:** questions per book.
  - **Bar:** questions per chapter (with a book selector).
  - **Line:** questions per day, last 14 days.
  - **Top students** list, and a **recent questions** feed (student · book · chapter · question · time). Tap a row to open that chat read-only.
  - Pull to refresh.

Polish: Material 3, one seed colour, dark mode, empty states, and error snackbars.

## Phase 5: Test with real data (1 hour)

- [ ] Create demo accounts: 1 teacher and 3 students (`student1..3@booksage.demo`).
- [ ] As each student, ask 5 to 10 questions across both books, so the dashboard graphs have real data.
- [ ] **The 20-turn test:** in one chat, ask 20+ questions. Then ask "what was the first thing I asked you?" and a vague follow-up like "explain that experiment again". Both must work.
- [ ] Ask something not in the book ("who won the 2022 World Cup?"). It must say the book doesn't cover it.
- [ ] Check RLS: student1 must not see student2's chats.
- [ ] `flutter analyze` clean; a few unit tests (chunker, message-window logic).

## Phase 6: Ship (1.5 hours)

- [ ] `flutter build apk --release --dart-define=...`. Rename it `BookSage.apk`.
- [ ] README: screenshots, architecture diagram, how memory works, how retrieval works, book sources and licenses, demo logins, setup steps.
- [ ] Push to GitHub (public repo `booksage`). Never commit keys: add `.env` to `.gitignore`; only the anon key may appear in docs.
- [ ] Attach the APK to a **GitHub Release**, so the link works even if the email attachment is blocked.
- [ ] **Demo video (5 min max).** Suggested script:

| Time | Show |
|---|---|
| 0:00 to 0:20 | Who you are and what BookSage does |
| 0:20 to 1:40 | Student: sign in, pick a book, ask 3 questions, a follow-up, source chips, history, a second chat |
| 1:40 to 2:30 | Teacher: dashboard graphs, recent questions, open a student's chat |
| 2:30 to 4:30 | Code: schema + RLS → `ingest.py` chunking → `ask` function (condense, retrieve, answer, summary memory) → Flutter structure |
| 4:30 to 5:00 | What you'd add next: streaming answers, PDF upload by teachers, quizzes from chapters |

- [ ] **Email** to `hr@dumroo.ai` and `thakur@dumroo.ai`, subject "Take-home assignment: BookSage – Yogisha Rani". Include the APK (or the release link), the repo link, the video link (Drive or YouTube unlisted), and the demo logins.

---

## If time runs short, cut in this order

1. Rolling summary: keep only the last-N-messages window (still passes 20 turns if N is about 20).
2. Fewer dashboard charts: keep per-book and per-chapter.
3. Rename/delete chats.

Never cut: two books retrieved from Supabase, student and teacher logins, history, follow-up memory, and the dashboard with at least one graph.
