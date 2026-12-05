# BookSage user guide

BookSage is a study app for US high-school students. You read open textbooks, ask questions about them, and test yourself. The answers come only from the book.

Teachers get a dashboard that shows what their students are asking.

**Books in the app** (OpenStax, CC BY 4.0):

| Book | Subject | Chapters |
|---|---|---|
| Biology 2e | Science | 4–6: cells, membranes, metabolism |
| U.S. History | History | 5–7: road to revolution, independence, the new republic |
| American Government 3e | Civics | 2–4: the Constitution, federalism, civil liberties |

To log in and test, see [TEST_ACCOUNTS.md](TEST_ACCOUNTS.md). It has ready-made emails and passwords, plus free school IDs for creating your own account.

---

## 1. Signing in

The app opens with a short animated splash screen, then shows the login card. Tap the **Student** or **Teacher** tab at the top of the card to say which you are. The tab only changes the wording: your school ID decides your role.

**Sign in with email.** Enter your email and password, then tap **Start studying**.

**Create an account with email**
1. Tap **New here? Create an account**.
2. Enter your name, email and a password (6+ characters).
3. Enter the **school ID** your school gave you: `STU-…` for students, `TCH-…` for teachers. As you type, the app shows whether the ID is a student ID, a teacher ID, already used, or not found.
4. Tap **Create account**.

**Continue with Google**
1. Pick your Google account.
2. The first time, BookSage asks for your school ID. This is how it knows whether you are a student or a teacher. Email addresses can't tell, and every school formats them differently.

Each school ID works for one account only.

**First time in:** a short tour points at each part of the app and explains it. Tap **Next** to move on, or **Skip** to close it. You can take it again any time from **Me → Take the app tour again**.

## 2. Student screens

The bottom bar has four tabs: **Home, Library, Ask Sage, Me**.

### Home
- **Player card:** your level, XP bar, study streak, topics finished and quiz accuracy.
- **Quest log:** today's study plan. Tap **Add a quest**, type a task (for example "Read 4.2") and tap **Add**. Tick a task when it's done for +5 XP. Each quest pays once. Swipe a task to the left to delete it.
- **Continue reading:** jumps back to the last topic you opened.
- **Quick access:** shortcuts to the library, chat, practice and themes.
- **Your books:** tap a book to open it.

### Library and reading
1. Pick a book to see its chapters. Each chapter lists its topics, and finished topics get a check mark.
2. Open a topic. It has three tabs:
   - **READ:** the textbook section, with learning objectives at the top. Use the text-size buttons at the top right to make the text smaller or bigger.
   - **KEY TERMS:** the topic's vocabulary with definitions.
   - **PRACTICE:** tap **Start quiz** for a 5-question quiz, or **Ask Sage about this** to open a chat on the book.
3. Tap **Mark as finished (+20 XP)** at the end of a topic. Each topic pays once.

XP is capped at 300 a day.

### Quizzes
- Multiple-choice and true/false questions are checked straight away. A correct answer gives +10 XP the first time you get that question right.
- For short-answer questions, type your answer and tap **Check answer** to see the model answer. Then tap **Got it!** or **Not yet**.
- Every question shows an explanation after you answer.

### Ask Sage (the book chat)
1. Tap **New chat** and pick a book. You can also tap **Ask about this book** inside a book.
2. Type a question, or tap one of the starter questions.
3. Sage answers **only from that book**. Under each answer, the chips show where it came from, like `Ch. 5 · 5.2 · p. 12`. Tap a chip to read the exact passage, then **Open this topic** to read the whole section.
4. Follow-up questions work, like "why?", "explain that again" or "ask me questions on it". Sage remembers the conversation, including long chats: after many messages it keeps a short summary of what you covered.
5. If something isn't in the book, Sage says so instead of making it up.

**Managing chats**
- All your chats are listed on the **Ask Sage** tab, newest first.
- Long-press a chat to rename it.
- Swipe it left to delete it.

**If the AI is unavailable** (no internet to the AI service, or it's busy), BookSage still answers with its own offline helper. It picks the most relevant sentences straight from the book, and the answer is marked *quick answer by the offline helper*.

### Me
- **Change your picture:** tap it and choose a character.
- **Change your name:** tap it, type the new name, then tap **Save**.
- **Theme:**
  - Matcha Latte (the default)
  - Hydrangea
  - Cantaloupe
  - Forest Night (dark)
  - Sakura Night (dark)
  - Match my phone (light by day, dark at night)
- **Your school ID** and school are shown under your name.
- **Take the app tour again.**
- **Sign out.**

## 3. Teacher screens

Teachers see a **Dashboard** in place of Home:

- **Class at a glance:** total questions asked, active students, chats and quiz accuracy.
- **Questions per book:** which books get the most questions.
- **Questions per chapter:** pick a book to see which chapters students ask about most.
- **Last 14 days:** questions per day.
- **Most curious students:** who asks the most, and their favourite book.
- **Recent questions:** the latest questions. Tap one to read the whole chat (read-only).

The dashboard counts only students. A teacher's own questions don't appear on it.

Pull down to refresh. Teachers can also use the Library and Ask Sage like students.

## 4. Privacy and roles

- Students see only their own chats, progress and tasks.
- Teachers can read student questions and progress, but can't change them.
- The role comes only from the school ID, which the database checks. Nobody can make themselves a teacher.

## 5. Troubleshooting

| Problem | What to do |
|---|---|
| "School ID not found" | Check the letters. IDs look like `STU-9T69KY`. Use an ID from your school, or from TEST_ACCOUNTS.md for testing. |
| "Already linked to another account" | Each ID works once. Use a different free ID, or sign in to the account that has it. |
| Google sign-in fails | While the app is in Google's testing mode, only approved Google accounts can sign in. Use email sign-up instead. |
| Answers are marked "offline helper" | The AI service couldn't be reached. Answers still come from the book. Try again in a minute for a full AI answer. |
| The tour didn't appear | It shows once per account on each phone. Open **Me → Take the app tour again**. |
