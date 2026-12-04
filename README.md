# BookSage

An AI study companion that answers questions from two books. Students ask in plain language and get answers grounded in the book text. Teachers see what students ask about, on a dashboard with graphs.

Built as the take-home assignment for the **Dumroo.ai Mobile Developer Intern** role (dev round with Thakur Harish, 3 Dec 2026).

---

## The assignment (what Dumroo asked for)

From the interview on 3 Dec 2026:

| # | Requirement | Notes |
|---|---|---|
| 1 | **Flutter app, Supabase backend** | Their production backend is also Supabase. |
| 2 | **Two books, about 100 pages each** | Chunk them and store the chunks in Supabase. You may pick the books. |
| 3 | **Groq API for the AI part** | AI only handles the natural-language side: the answer comes from the stored book text, reworded. |
| 4 | **Two logins: student and teacher** | |
| 5 | **Student:** pick a book, ask any question in natural language, get a proper answer | Answer must come from the book, not general knowledge. |
| 6 | **History section** | Past chats the student can reopen. |
| 7 | **Short-term memory** | "After 20 chats also, we are asking something, it should be answered properly. It should remember that." No long-term memory needed. |
| 8 | **Multiple chats** | Bonus ("brownie point"). |
| 9 | **Teacher:** same search as students **plus a dashboard** | Which questions students asked, how many students are interested in which book or chapter, **shown as graphs**. |
| 10 | No Play Store deploy | Just the APK. |

### What to submit

Send **one email to both `hr@dumroo.ai` and `thakur@dumroo.ai`** with:

1. **APK** (release build) so they can install and test it.
2. **GitHub repo link** (public, or invite them).
3. **Demo video, 5 minutes max.** Show the app, then explain the main parts of the code.

**Deadline:** Saturday 5 Dec 2026, but the plan is to send it on **Friday 4 Dec**.
Anyone on their team may review it. If it passes, the next step is the **HR round** (no more technical rounds).

---

## Architecture

```
Flutter app (student / teacher)
   │  supabase_flutter: auth, tables, realtime
   ▼
Supabase
   ├── Auth (email + password, role stored in profiles)
   ├── Postgres + pgvector
   │     books · chunks(embedding vector) · chats · messages
   │     RLS: students see only their own chats; teachers read everything
   ├── RPC match_chunks(): cosine-similarity search inside one book
   ├── Dashboard views/RPCs: questions per book, per chapter, per day, top students
   └── Edge Function "ask"
         1. verify the user (JWT)
         2. rewrite a follow-up into a standalone question using recent messages
         3. embed it (Supabase built-in gte-small, 384 dims, free, no extra key)
         4. match_chunks → top 5 passages
         5. Groq (llama-3.3-70b-versatile): answer ONLY from these passages
         6. save question + answer + sources (chapter, page) to messages
```

**Why an Edge Function?** The Groq key stays on the server as a Supabase secret, so it is never inside the APK. Also, Groq has no embeddings API, which is why the plan uses Supabase's built-in `gte-small` model for embeddings.

### How memory works (the "20 chats" test)

- Every message is stored in the `messages` table, per chat.
- On each question the function sends Groq the **last ~10 messages** of that chat, plus a **rolling summary** (`chats.summary`) of everything older.
- Every ~10 turns, Groq rewrites the summary to include the newest turns.
- Follow-ups like "explain that again more simply" or "what did he say about it in chapter 2?" are first **rewritten into a full question** before searching the book. This is what makes the 20th question still work.

### How retrieval works

- Each book is split into chunks of about 800 characters with about 150 characters of overlap, keeping the **chapter and page** of each chunk.
- Each chunk is embedded once at upload time and stored in `chunks.embedding`.
- A question is embedded the same way, and the 5 closest chunks from the chosen book are sent to Groq.
- If the passages don't cover the question, the model must say the book doesn't cover it, instead of making something up.
- The answer screen shows **source chips** (Chapter, page), which proves the answer came from the book.

---

## Books (in the database)

Three open textbooks used in US high schools, by **OpenStax, Rice University, licensed CC BY 4.0** (access for free at openstax.org). The real section text is stored, split into chapters → topics → ~800-character passages ("context", with page numbers) plus practice questions with answers.

| Book | Subject | Chapters | Topics | Passages | Questions |
|---|---|---|---|---|---|
| Biology 2e | Science | 4 Cell Structure · 5 Plasma Membranes · 6 Metabolism | 15 | 284 | 75 |
| U.S. History | History | 5 Imperial Reforms and Colonial Protests · 6 War for Independence · 7 Creating Republican Governments | 13 | 315 | 65 |
| American Government 3e | Civics | 2 The Constitution · 3 Federalism · 4 Civil Liberties | 14 | 528 | 70 |

Source JSON: `content/*.json`. Loader: `tools/seed_books.py`.

---

## Setup

Config follows the same method as pyq_mvp: values are compiled in with `--dart-define-from-file=.env` (the file is never bundled). `.env` holds **public values only** (URL, anon key). The service-role key lives in `tools/.env` for local scripts and never goes in the app.

```bash
# 1. Database: Supabase → SQL Editor → run supabase/migrations/001_init.sql
# 2. Demo logins + content (uses tools/.env)
python tools/create_dev_users.py
python tools/seed_books.py
# 3. Run / build
flutter run --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env
```

Demo logins (password `BookSage#2026`): `student@booksage.demo`, `student2@booksage.demo`, `student3@booksage.demo`, `teacher@booksage.demo`. School IDs and free IDs for new accounts: [docs/TEST_ACCOUNTS.md](docs/TEST_ACCOUNTS.md). How to use the app: [docs/USER_GUIDE.md](docs/USER_GUIDE.md).

**Needs you:** `python tools/notify_me.py "message"` beeps and says "Claude needs you" until Ctrl+Space.

### Status
- Done: schema + RLS, 3 books loaded, email/password auth, student app (home, quest log, library, reader, key terms, quizzes with XP, chat history), teacher dashboard (charts), 5 themes.
- Chat answers currently quote the best-matching book passages (keyword search). Next: Groq `ask` Edge Function (set `AI_ENABLED=true` in `.env` once deployed) and Google sign-in.

---

## Pay and terms (from the interview, for reference)

6-month internship in three 2-month phases: **₹5,000/month** (months 1 to 2), **₹10,000/month** (months 3 to 4), **₹15,000/month** (months 5 to 6), **₹60,000 total**. Confirm in writing at the HR round, along with the working hours (the listing said 8 AM to 5 PM US time).

See [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md) for the step-by-step build plan.
