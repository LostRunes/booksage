"""Fill the demo student accounts with realistic activity, so the teacher dashboard has data.

    python tools/seed_demo_activity.py          # wipe the demo students' activity, then seed it again
    python tools/seed_demo_activity.py --clean  # only wipe it

Only touches student@ / student2@ / student3@booksage.demo. Questions go through the real
`ask` Edge Function (real AI answers from the book); afterwards the messages are back-dated
over the last two weeks so the "Last 14 days" chart has a shape.

Maya also gets one long chat (21 questions, starting with her name and favourite topic), for
showing the short-term memory live: open "Long memory test" and ask "What was the first thing
I asked you, and what's my name?".
"""
import datetime as dt
import json
import pathlib
import random
import sys
import time
import urllib.error
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from supa import rest  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
ENV = dict(l.split("=", 1) for l in (ROOT / ".env").read_text(encoding="utf-8").splitlines() if "=" in l)
URL, ANON = ENV["SUPABASE_URL"], ENV["SUPABASE_KEY"]
PASSWORD = "BookSage#2026"

MEMORY_CHAT = [
    "Hi, I'm Maya and my favourite topic is federalism. What is federalism?",
    "What is the Bill of Rights?", "What does the First Amendment protect?", "What is due process?",
    "What were the Articles of Confederation?", "Why did the Articles fail?", "What is the Great Compromise?",
    "What is separation of powers?", "What are checks and balances?", "What is the Supremacy Clause?",
    "What are enumerated powers?", "What is dual federalism?", "What is cooperative federalism?",
    "What are civil liberties?", "What is the Second Amendment about?", "What does the Fourth Amendment protect?",
    "What is the Fifth Amendment?", "What is the Establishment Clause?", "What is selective incorporation?",
    "What are the Federalist Papers?", "What is ratification?",
]

# (email, [(book slug, days ago, [questions]), ...])
PLAN = [
    ("student@booksage.demo", [
        ("biology-2e", 12, ["What does the cell membrane do?", "How are prokaryotic cells different from eukaryotic cells?",
                            "explain it more simply"]),
        ("biology-2e", 8, ["What is ATP?", "How do enzymes speed up reactions?", "What is diffusion?"]),
        ("american-government", 1, MEMORY_CHAT),
    ]),
    ("student2@booksage.demo", [
        ("us-history", 11, ["Why did colonists protest the Stamp Act?", "What were the Townshend Acts?",
                            "What happened at the Boston Tea Party?"]),
        ("us-history", 6, ["summarise chapter 6", "What happened at the Battle of Saratoga?",
                           "Why was the French alliance important?"]),
        ("american-government", 3, ["What is the Bill of Rights?", "What does the First Amendment protect?"]),
    ]),
    ("student3@booksage.demo", [
        ("biology-2e", 9, ["explain photosinthesis", "What do mitochondria do?", "What is osmosis?"]),
        ("us-history", 5, ["Who wrote Common Sense?", "What was Shays' Rebellion?"]),
        ("american-government", 2, ["What are checks and balances?", "What is the Supremacy Clause?"]),
    ]),
]
PROFILE = {  # xp, streak
    "student@booksage.demo": (340, 6), "student2@booksage.demo": (260, 4), "student3@booksage.demo": (190, 3),
}


def api(method, path, body=None, token=None, timeout=90):
    req = urllib.request.Request(URL + path, method=method, data=None if body is None else json.dumps(body).encode(),
                                 headers={"apikey": ANON, "Authorization": f"Bearer {token or ANON}",
                                          "Content-Type": "application/json", "Prefer": "return=representation"})
    try:
        raw = urllib.request.urlopen(req, timeout=timeout).read()
        return json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        return {"HTTP": e.code, "body": e.read().decode()[:200]}


def login(email):
    r = api("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": PASSWORD})
    return r["access_token"], r["user"]["id"]


def clean(user_ids):
    ids = ",".join(user_ids)
    for table in ("chats", "quiz_attempts", "topic_progress"):
        rest("DELETE", table, query=f"?user_id=in.({ids})", prefer="return=minimal")
    print("wiped chats, quiz attempts and reading progress for the demo students")


def iso(when):
    return when.astimezone(dt.timezone.utc).isoformat()


def main():
    users = {email: login(email) for email, _ in PLAN}
    clean([uid for _, uid in users.values()])
    if "--clean" in sys.argv:
        return
    books = {b["slug"]: b["id"] for b in rest("GET", "books", query="?select=id,slug")}
    now = dt.datetime.now(dt.timezone.utc)
    rnd = random.Random(7)

    for email, chats in PLAN:
        token, uid = users[email]
        for slug, days_ago, questions in chats:
            chat = api("POST", "/rest/v1/chats", {"user_id": uid, "book_id": books[slug]}, token)[0]
            for q in questions:
                for attempt in range(3):
                    r = api("POST", "/functions/v1/ask", {"chat_id": chat["id"], "question": q}, token)
                    if isinstance(r, dict) and r.get("answer"):
                        break
                    time.sleep(5)  # rate limited: wait and retry
                print(f"  {email.split('@')[0]:9} {r.get('model', 'FAILED') if isinstance(r, dict) else 'FAILED':28} {q[:60]}")
                time.sleep(1.5)
            # Back-date the chat and its messages to the planned day, a minute or two apart.
            start = (now - dt.timedelta(days=days_ago)).replace(hour=rnd.randint(15, 20), minute=rnd.randint(0, 50))
            msgs = rest("GET", "messages", query=f"?select=id&chat_id=eq.{chat['id']}&order=id.asc")
            for i, m in enumerate(msgs):
                rest("PATCH", "messages", {"created_at": iso(start + dt.timedelta(minutes=i))},
                     query=f"?id=eq.{m['id']}", prefer="return=minimal")
            end = start + dt.timedelta(minutes=len(msgs))
            rest("PATCH", "chats", {"created_at": iso(start), "updated_at": iso(end)},
                 query=f"?id=eq.{chat['id']}", prefer="return=minimal")
            if slug == "american-government" and questions is MEMORY_CHAT:
                rest("PATCH", "chats", {"title": "Long memory test"}, query=f"?id=eq.{chat['id']}", prefer="return=minimal")

        # Quiz attempts and finished topics, spread over the same two weeks.
        qs = rest("GET", "questions", query="?select=id,book_id,chapter_id,topic_id,kind&kind=neq.short&limit=400")
        picked = rnd.sample(qs, 14)
        rest("POST", "quiz_attempts", [{
            "user_id": uid, "question_id": q["id"], "book_id": q["book_id"], "chapter_id": q["chapter_id"],
            "given": "demo", "is_correct": rnd.random() < 0.72,
            "created_at": iso(now - dt.timedelta(days=rnd.randint(0, 13), hours=rnd.randint(0, 8))),
        } for q in picked], prefer="return=minimal")
        topics = list({q["topic_id"] for q in picked})[:4]
        rest("POST", "topic_progress", [{"user_id": uid, "topic_id": t, "status": "done"} for t in topics],
             prefer="return=minimal")
        xp, streak = PROFILE[email]
        rest("PATCH", "profiles", {"xp": xp, "streak": streak, "last_active": now.date().isoformat()},
             query=f"?id=eq.{uid}", prefer="return=minimal")
    print("done: open the teacher account to see the dashboard")


if __name__ == "__main__":
    main()
