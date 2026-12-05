# BookSage

A study app for high-school students, built with Flutter and Supabase. Students pick a textbook and ask questions in plain language, and the answers come only from that book, with the chapter, section and page cited. Teachers get the same library and chat, plus a dashboard with graphs of what students are asking.

- Full project documentation: [docs/DOCUMENTATION.md](docs/DOCUMENTATION.md)
- How to use the app: [docs/USER_GUIDE.md](docs/USER_GUIDE.md)
- Test accounts and school IDs: [docs/TEST_ACCOUNTS.md](docs/TEST_ACCOUNTS.md)

## Features

**Students**
- Sign in with email or Google. Every account claims a school ID: `STU-…` makes it a student account, `TCH-…` a teacher account. The database sets the role, so nobody can make themselves a teacher.
- Three textbooks, split into chapters, topics and passages. Each topic has the text, key terms and a short quiz.
- **Ask Sage:** answers come from the book only, with source chips that show the exact passage. Spelling mistakes are corrected, and requests like "summarise chapter 1" work.
- Chat history: as many chats per book as you want, saved and reopenable. You can rename or delete them.
- XP, levels, streaks, a daily quest log and five themes. Matcha Latte is the default.
- An animated pixel-art splash screen, and a guided tour on first sign-in.

**Teachers**
- Everything students have, plus a dashboard:
  - total questions and active students
  - questions per book and per chapter
  - activity over the last 14 days
  - the most curious students
  - the latest questions, each of which opens the chat read-only

## Architecture

```
Flutter app (Riverpod, go_router)
   │  supabase_flutter: auth, tables, RPCs
   ▼
Supabase
   ├── Auth: email/password and Google; role comes from a claimed school ID
   ├── Postgres
   │     books · chapters · topics · chunks (full-text index) · questions
   │     chats · messages · quiz_attempts · topic_progress · profiles · school_ids
   │     RLS: students see only their own data; teachers can read student activity
   │     search_passages(), fix_spelling(), dashboard RPCs (teachers only)
   └── Edge Function "ask"
         1. verify the user
         2. load the last 10 messages and the chat's rolling summary
         3. correct spelling against the book's vocabulary, then find the best passages
            (or the chapter outline, for "summarise chapter N")
         4. answer only from those passages, citing the source
         5. save the question and answer; every 10 messages, update the summary
```

**AI models:** Groq first (`gpt-oss-120b`, `qwen3.8-27b`, `gpt-oss-20b`), then Gemini, then Gemma 4. Each model gets 10 seconds, within an 18-second total. If they all fail, the app answers offline with its own algorithm ([lib/data/local_answerer.dart](lib/data/local_answerer.dart)), which quotes the best-matching book sentences.

**Short-term memory:** each question is sent with the last 10 messages and a running summary of everything older, so the AI still remembers the start of a chat after 20+ questions.

**API keys** stay in Supabase secrets on the server and are never inside the APK.

## Books

Open textbooks by **OpenStax, Rice University, licensed CC BY 4.0** (free at openstax.org):

| Book | Chapters | Passages | Quiz questions |
|---|---|---|---|
| Biology 2e | 4 Cell Structure · 5 Plasma Membranes · 6 Metabolism | 284 | 75 |
| U.S. History | 5 Imperial Reforms and Colonial Protests · 6 War for Independence · 7 Creating Republican Governments | 315 | 65 |
| American Government 3e | 2 The Constitution · 3 Federalism · 4 Civil Liberties | 528 | 70 |

Source content: `content/*.json`. Loader: `tools/seed_books.py`.

## Project layout

| Path | What's there |
|---|---|
| `lib/features/` | Screens: auth, home, library, chat, dashboard, profile, shell, tour, splash |
| `lib/data/` | Supabase repository, models, offline answerer |
| `lib/ui/` | Shared widgets and pixel-art sprites |
| `lib/core/` | Config and themes |
| `supabase/migrations/` | Database schema, RLS, search, school-ID, dashboard and XP functions |
| `supabase/functions/ask/` | The AI Edge Function |
| `tools/` | Scripts to seed books, demo users and demo activity, and to deploy the function |

## Setup

`.env` in the project root holds public values only (Supabase URL and anon key, Google web client ID), compiled in with `--dart-define-from-file`. See `.env.example`. Server keys go in `tools/.env` (gitignored) for the local scripts.

```bash
# 1. Database: run supabase/migrations/001 to 005, in order, in the Supabase SQL Editor
# 2. Content and demo logins
python tools/create_dev_users.py
python tools/seed_books.py
python tools/seed_demo_activity.py   # optional: chats and quiz activity for the dashboard
# 3. AI function (sets the Groq and Gemini secrets, then deploys)
powershell tools/deploy_ai.ps1
# 4. Run or build
flutter run --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env
```
