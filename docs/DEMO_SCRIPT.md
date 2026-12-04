# BookSage demo video script (5 minutes max)

The video has two parts: about **3½ minutes of the app**, then about **1¼ minutes of code**. The timings add up to about 4:45, so you have 15 seconds spare.

Read the **SAY** lines in your own words; they're a guide, not a script to recite. The **DO** lines are what to tap or open.

---

## Before you record (10 minutes of prep)

1. **Demo data:** the demo students already have chats, quizzes and XP, so the teacher dashboard has graphs. To refresh it, run `python tools/seed_demo_activity.py` from the project folder (takes about 5 minutes).
2. **Phone:**
   - Install the latest APK.
   - Sign out.
   - Turn on Do Not Disturb.
   - Use the Matcha Latte theme.
   - Start the screen recorder. Or mirror the phone on the laptop with `scrcpy` and record both parts on the laptop.
3. **Warm up the AI:** sign in once and ask any question, then sign out. The first question after a quiet period is a few seconds slower.
4. **Laptop:**
   - Open VS Code with these tabs in this order, and zoom in (Ctrl +) so the code is readable:
     1. `supabase/migrations/001_init.sql`
     2. `supabase/functions/ask/index.ts`
     3. `lib/data/local_answerer.dart`
     4. `supabase/migrations/002_school_ids.sql`
     5. `supabase/migrations/003_fuzzy_search.sql`
   - Have a terminal ready if you want to show `tools/seed_books.py`.
5. **Logins** (password `BookSage#2026` for both):
   - Student: `student@booksage.demo` (Maya)
   - Teacher: `teacher@booksage.demo` (Ms. Rivera)
6. **The tour:** it appears the first time each account signs in on a phone. Show the first two steps, then tap **Skip**. If it already ran on that phone, open Me → Take the app tour again for a second, or leave it out.

---

## Part 1: the app

### 0:00 – 0:20 · Intro (login screen)
**SAY:** "Hi, I'm [your name]. This is BookSage, a study app for US high-school students. Students read real textbooks, ask questions in plain English, and get answers that come only from the book. Teachers get a dashboard of what students are asking. It's built with Flutter and Supabase, and the AI runs on Groq."

### 0:20 – 0:45 · Sign in as a student
**DO:** tap **Student** (the card gets highlighted), type `student@booksage.demo` and the password, then tap **Start studying**. Show 2 tour steps, then Skip.

**SAY:** "There are separate student and teacher logins: email or Google. The role isn't something you pick: every account claims a school ID. STU means student, TCH means teacher, and the database checks it, so nobody can make themselves a teacher. New users get a short guided tour."

### 0:45 – 1:05 · Home and the books
**DO:** scroll Home slowly (player card, quest log, books), then tap **Library**.

**SAY:** "The home screen is a cozy study planner: level and XP, a streak, and a quest log for today's tasks. There are three OpenStax textbooks used in US schools: Biology, U.S. History and American Government. They're stored in Supabase as chapters, topics, about 1,100 passages and 210 quiz questions."

### 1:05 – 1:25 · Reading and practice
**DO:** open **Biology 2e** → any topic. Swipe READ → KEY TERMS → PRACTICE, tap **Start quiz** and answer one question.

**SAY:** "Each topic has the textbook text, key terms, and a short quiz. Right answers and finished topics earn XP."

### 1:25 – 2:15 · Ask Sage: answers from the book only
**DO:**
1. Go back, tap **Ask about this book** (or Ask Sage → New chat → Biology).
2. Ask: **What do mitochondria do?** When the answer arrives, tap a source chip (`Ch. 4 · 4.3 · p. …`) to show the passage.
3. Ask: **why is that important?**
4. Ask: **explain photosinthesis** (spelled wrong on purpose).
5. Ask: **summarise chapter 1**.

**SAY** (while answers load):
- "I'm asking in normal language. The answer is built from the matching book passages, and every answer cites the chapter, section and page. Tapping a source shows the exact text it used."
- "Follow-ups work, because it keeps the conversation."
- "Typos are fine. 'Photosinthesis' is corrected against the book's own words before searching."
- "And 'chapter 1' is understood as the first chapter in the app. It summarises the chapter section by section."

Optional, if you have time: ask **Who won the 2022 World Cup?** It replies "The book doesn't cover that."

### 2:15 – 2:40 · Short-term memory after 20+ messages
**DO:** go to **Ask Sage** and open **Long memory test**. Scroll quickly through the 21 questions, then ask: **What was the first thing I asked you, and what's my name?**

**SAY:** "The brief said it must still remember after 20 chats. This chat already has 21 questions. The AI only gets the last 10 messages, plus a running summary that's updated every 10 messages, so it still knows how the chat began." (It answers: Maya, federalism.)

### 2:40 – 2:55 · History and multiple chats
**DO:** go back to the Ask Sage list. Long-press a chat to show rename, then cancel.

**SAY:** "All chats are saved per book, newest first. Students can have as many as they want, reopen any of them, rename them or swipe to delete."

### 2:55 – 3:30 · Teacher dashboard
**DO:** Me → **Sign out**. Pick **Teacher**, sign in as `teacher@booksage.demo`, then scroll the dashboard. Switch the book chip under "Questions per chapter". Tap a recent question to open the chat (read-only).

**SAY:** "Teachers get the same library and chat, plus a dashboard. It shows total questions, active students, questions per book and per chapter, activity over the last 14 days, the most curious students, and the latest questions. They can open any of them read-only. Row-level security means students only ever see their own data."

---

## Part 2: the code

### 3:30 – 3:50 · Data model
**DO:** show `001_init.sql`: scroll to `books`, `chapters`, `topics`, `chunks`, then `search_passages`.

**SAY:** "In Supabase, a book has chapters, chapters have topics, and topics have chunks: about 800-character passages with a full-text search index, plus the questions. `search_passages` ranks the passages for a question. Dashboard numbers come from SQL functions that only teachers can call."

### 3:50 – 4:20 · The AI pipeline
**DO:** show `supabase/functions/ask/index.ts`: point at `MODELS`, then `findPassages` / `chapterContext`, then the system prompt.

**SAY:** "Questions go to this Edge Function. It checks the user, loads the last 10 messages and the running summary, and finds the best passages. For whole-chapter requests, it uses the chapter outline. The prompt only allows answers from those passages, with a citation. Groq answers first. If Groq is rate-limited it falls back to Gemini, then Gemma 4, all inside an 18-second budget. Both messages are saved, and every 10 messages the summary is updated. That's the short-term memory."

### 4:20 – 4:35 · Offline fallback
**DO:** show `lib/data/local_answerer.dart`.

**SAY:** "If every AI model is down, the app still answers with its own algorithm. It scores book sentences by rare keywords, question type and phrase matches, then returns the best two or three, word for word from the book."

### 4:35 – 4:45 · Roles and fuzzy search
**DO:** briefly show `002_school_ids.sql`, then `003_fuzzy_search.sql`.

**SAY:** "School IDs are claimed in the database, so roles can't be faked. Fuzzy search fixes spelling with trigram matching against each book's vocabulary."

### 4:45 – 5:00 · Close
**SAY:** "The APK, the GitHub repo, and a user guide with test accounts are all in my email. Thanks for watching!"

---

## If something goes wrong while recording

| Problem | What to do |
|---|---|
| An answer is slow (over 8 s) | Keep talking over it. It's falling back to the next model. |
| An answer says "offline helper" | Say: "Here the AI was busy, so the built-in fallback answered straight from the book." That's a feature, not a failure. |
| The tour appears again | Tap Skip. |
| The dashboard looks empty | Run `python tools/seed_demo_activity.py` again, then pull down to refresh. |
