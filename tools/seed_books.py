"""Load content/*.json into Supabase: books → chapters → topics → chunks (retrieval passages) + questions.

Re-running replaces a book (delete by slug cascades to everything under it).
Usage: python tools/seed_books.py [content/biology.json ...]   (default: every file in content/)
"""
import json
import pathlib
import re
import sys

from supa import call, rest

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHUNK_CHARS, OVERLAP_CHARS, WORDS_PER_PAGE = 800, 150, 350
ORDER = {"biology-2e": 0, "us-history": 1, "american-government": 2}


def sentences(text: str) -> list[str]:
    out = []
    for para in re.split(r"\n\s*\n", text):
        para = para.strip()
        if para:
            out += re.split(r"(?<=[.!?])\s+(?=[A-Z\"“(\[])", para)
    return out


def chunk(text: str) -> list[str]:
    """~800-char passages built from whole sentences, with ~150 chars of overlap."""
    chunks, cur = [], []
    for s in sentences(text):
        if cur and len(" ".join(cur)) + len(s) > CHUNK_CHARS:
            chunks.append(" ".join(cur))
            tail, size = [], 0
            for prev in reversed(cur):  # carry the last sentence(s) as overlap
                if size + len(prev) > OVERLAP_CHARS and tail:
                    break
                tail.insert(0, prev)
                size += len(prev)
                if size >= OVERLAP_CHARS:
                    break
            cur = tail if len(" ".join(tail)) < CHUNK_CHARS // 2 else []
        cur.append(s)
    if cur:
        chunks.append(" ".join(cur))
    return chunks


def batched(rows, n=200):
    for i in range(0, len(rows), n):
        yield rows[i:i + n]


def seed(path: pathlib.Path) -> None:
    data = json.loads(path.read_text(encoding="utf-8"))
    b = data["book"]
    rest("DELETE", "books", query=f"?slug=eq.{b['slug']}", prefer=None)
    book = rest("POST", "books", {**b, "sort_order": ORDER.get(b["slug"], 9)})[0]
    words_so_far = 0
    n_topics = n_chunks = n_q = 0

    for ch in data["chapters"]:
        chapter = rest("POST", "chapters", {"book_id": book["id"], "number": ch["number"],
                                            "title": ch["title"], "summary": ch.get("summary")})[0]
        for ti, t in enumerate(ch["topics"]):
            topic = rest("POST", "topics", {
                "book_id": book["id"], "chapter_id": chapter["id"], "number": t["number"], "sort_order": ti,
                "title": t["title"], "summary": t.get("summary"),
                "learning_objectives": t.get("learning_objectives", []), "key_terms": t.get("key_terms", []),
                "est_minutes": t.get("est_minutes", 10), "source_url": t.get("source_url"), "content": t["content"],
            })[0]
            n_topics += 1

            rows = []
            for seq, c in enumerate(chunk(t["content"])):
                rows.append({"book_id": book["id"], "chapter_id": chapter["id"], "topic_id": topic["id"],
                             "seq": seq, "page": 1 + words_so_far // WORDS_PER_PAGE, "content": c})
                words_so_far += len(c.split()) * (CHUNK_CHARS - OVERLAP_CHARS) // CHUNK_CHARS
            for part in batched(rows):
                rest("POST", "chunks", part, prefer=None)
            n_chunks += len(rows)

            qs = [{"book_id": book["id"], "chapter_id": chapter["id"], "topic_id": topic["id"],
                   "kind": q["kind"], "prompt": q["prompt"], "options": q.get("options", []),
                   "answer": q["answer"], "explanation": q.get("explanation"),
                   "difficulty": int(q.get("difficulty", 1)), "sort_order": qi}
                  for qi, q in enumerate(t.get("questions", []))]
            if qs:
                rest("POST", "questions", qs, prefer=None)
            n_q += len(qs)

    print(f"{b['title']}: {len(data['chapters'])} chapters, {n_topics} topics, {n_chunks} passages, "
          f"{n_q} questions, ~{1 + words_so_far // WORDS_PER_PAGE} pages")


if __name__ == "__main__":
    files = [pathlib.Path(a) for a in sys.argv[1:]] or sorted((ROOT / "content").glob("*.json"))
    for f in files:
        seed(f)
    # Rebuild the word list used for spelling-tolerant search (supabase/migrations/003_fuzzy_search.sql).
    try:
        print("search vocabulary:", call("POST", "/rest/v1/rpc/refresh_book_vocab", {}), "words")
    except RuntimeError as e:
        print("skipped vocabulary refresh (run migration 003 first):", e)
