// BookSage "ask": answers a student's question ONLY from the stored book passages.
// Flow: verify user → load chat + last 10 messages + rolling summary → retrieve passages
// → ask the AI (Groq first, then Gemini/Gemma; the first model that answers wins) → save both messages.
// If every model fails, it returns 503 and saves nothing; the app then answers with its
// own offline algorithm (lib/data/local_answerer.dart), so the student still gets an answer.
import { createClient } from "jsr:@supabase/supabase-js@2";

const GROQ_KEY = Deno.env.get("GROQ_API_KEY") ?? "";
const GEMINI_KEY = Deno.env.get("GEMINI_API_KEY") ?? "";
// Order: Groq (fastest) → Gemini → Gemma 4. Each is tried only if the one before fails or is rate-limited;
// if all fail, the app answers with its own offline algorithm.
const MODELS = [
  ...(GROQ_KEY ? ["groq:openai/gpt-oss-120b", "groq:qwen/qwen3.8-27b", "groq:openai/gpt-oss-20b"] : []),
  ...(GEMINI_KEY ? ["gemini-flash-lite-latest", "gemini-3.1-flash-lite", "gemma-4-26b-a4b-it", "gemma-4-31b-it"] : []),
];
const HISTORY = 10;
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

type Msg = { role: string; content: string }; // role: "user" | "assistant"
type Passage = {
  chunk_id: number; chapter_id: string; topic_id: string; chapter_number: number; chapter_title: string;
  topic_number: string; topic_title: string; page: number; content: string;
};

async function withTimeout<T>(ms: number, run: (signal: AbortSignal) => Promise<T>) {
  const ctl = new AbortController();
  const t = setTimeout(() => ctl.abort(), ms);
  try {
    return await run(ctl.signal);
  } finally {
    clearTimeout(t);
  }
}

function groq(model: string, system: string, msgs: Msg[], maxTokens: number) {
  return withTimeout(10000, async (signal) => {
    const r = await fetch("https://api.groq.com/openai/v1/chat/completions", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${GROQ_KEY}` },
      body: JSON.stringify({
        model,
        messages: [{ role: "system", content: system }, ...msgs],
        temperature: 0.3,
        // gpt-oss "thinks" first; keep it short so the answer isn't cut off.
        max_tokens: maxTokens + 400,
        ...(model.startsWith("openai/") ? { reasoning_effort: "low" } : {}),
        ...(model.startsWith("qwen/") ? { reasoning_format: "hidden" } : {}),
      }),
      signal,
    });
    if (!r.ok) throw new Error(`${model} ${r.status}`);
    const d = await r.json();
    const text = (d.choices?.[0]?.message?.content ?? "").replace(/<think>[\s\S]*?<\/think>/g, "").trim();
    if (!text) throw new Error(`${model} empty`);
    return text;
  });
}

function gemini(model: string, system: string, msgs: Msg[], maxTokens: number) {
  return withTimeout(10000, async (signal) => {
    const contents = msgs.map((m) => ({ role: m.role === "user" ? "user" : "model", parts: [{ text: m.content }] }));
    // Gemma models take no system instruction field, so the rules go into the first turn instead.
    const isGemma = model.startsWith("gemma");
    const body = {
      ...(isGemma ? {} : { systemInstruction: { parts: [{ text: system }] } }),
      contents: isGemma
        ? [{ role: "user", parts: [{ text: system }] }, { role: "model", parts: [{ text: "Understood." }] }, ...contents]
        : contents,
      generationConfig: { temperature: 0.3, maxOutputTokens: maxTokens },
    };
    const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": GEMINI_KEY },
      body: JSON.stringify(body),
      signal,
    });
    if (!r.ok) throw new Error(`${model} ${r.status}`);
    const d = await r.json();
    const parts = d.candidates?.[0]?.content?.parts ?? [];
    // Skip "thought" parts some models return; keep the final text.
    const text = parts.filter((p: { thought?: boolean }) => !p.thought).map((p: { text?: string }) => p.text ?? "").join("").trim();
    if (!text) throw new Error(`${model} empty`);
    return text;
  });
}

// The app waits 30 s, then answers offline. Stop starting new models after 18 s (each has 10 s max) so the
// server never saves a late second answer after the app has already given one.
const BUDGET_MS = 18000;

async function firstThatAnswers(system: string, msgs: Msg[], maxTokens = 700) {
  const errors: string[] = [];
  const start = Date.now();
  for (const m of MODELS) {
    if (Date.now() - start > BUDGET_MS) {
      errors.push("time budget used up");
      break;
    }
    try {
      const text = m.startsWith("groq:")
        ? await groq(m.slice(5), system, msgs, maxTokens)
        : await gemini(m, system, msgs, maxTokens);
      return { text, model: m };
    } catch (e) {
      errors.push(String(e));
    }
  }
  throw new Error(errors.join("; ") || "no AI key set");
}

// A question is a follow-up if it points back ("it", "that", "again") or has almost no words of its
// own ("why?"). A short but complete question like "What is federalism?" is not.
const STOP = new Set(["what", "is", "are", "was", "were", "the", "a", "an", "of", "to", "in", "and", "or", "do", "does",
  "did", "how", "why", "when", "who", "which", "can", "you", "me", "please", "tell", "explain", "about", "mean"]);
function isFollowUp(question: string) {
  const own = question.toLowerCase().match(/[a-z']+/g)?.filter((w) => w.length > 2 && !STOP.has(w)) ?? [];
  return own.length === 0 || /\b(it|that|this|they|them|those|these|he|she|his|her|more|again)\b/i.test(question);
}

// A complete question is searched by itself, so an earlier topic can't crowd out its passages.
// A follow-up ("why is it important?") is also searched together with the previous question.
async function findPassages(sb: ReturnType<typeof createClient>, bookId: string, question: string, history: Msg[]) {
  const search = async (q: string) =>
    ((await sb.rpc("search_passages", { p_book: bookId, p_query: q, p_limit: 6 })).data ?? []) as Passage[];
  const own = await search(question);
  const lastQ = [...history].reverse().find((m) => m.role === "user")?.content ?? "";
  if (!lastQ || !isFollowUp(question)) return own;
  const seen = new Set(own.map((p) => p.chunk_id));
  const more = (await search(`${question} ${lastQ}`)).filter((p) => !seen.has(p.chunk_id));
  // Alternate the two lists so neither the new words nor the earlier topic crowds the other out.
  const mixed: Passage[] = [];
  for (let i = 0; mixed.length < 6 && (i < more.length || i < own.length); i++) {
    if (more[i]) mixed.push(more[i]);
    if (own[i] && mixed.length < 6) mixed.push(own[i]);
  }
  return mixed;
}

// ---------- chapter requests: "summarise chapter 1", "first chapter", "chaptr 6 overview" ----------
const WORD_NUM: Record<string, number> = {
  one: 1, two: 2, three: 3, four: 4, five: 5, first: 1, "1st": 1, second: 2, "2nd": 2, third: 3, "3rd": 3,
  fourth: 4, "4th": 4, fifth: 5, "5th": 5,
};
// "ch", "chap", "chapter" and misspellings like "chaptr", "chpter".
const CH = String.raw`(?:ch|ch\w*p\w*)\.?`;

/** The chapter a question names: a number, "last", or null if it names none. */
function chapterAsked(q: string): number | "last" | null {
  const n = q.match(new RegExp(String.raw`\b${CH}\s*(\d+|one|two|three|four|five)\b`, "i"));
  if (n) return WORD_NUM[n[1].toLowerCase()] ?? Number(n[1]);
  const o = q.match(new RegExp(String.raw`\b(first|1st|second|2nd|third|3rd|fourth|4th|fifth|5th|last|final)\s+${CH}`, "i"));
  if (o) return /last|final/i.test(o[1]) ? "last" : WORD_NUM[o[1].toLowerCase()];
  return null;
}

type ChapterContext = { note: string; text: string; sources: Passage[] };

/**
 * For questions about a whole chapter, give the AI the chapter's outline (every section's summary,
 * objectives and key terms) instead of a few search hits. Chapters in the app are a slice of the
 * real book (e.g. U.S. History 5-7), so "chapter 1" is read as the first chapter here, with a note.
 */
async function chapterContext(sb: ReturnType<typeof createClient>, bookId: string, question: string, history: Msg[]) {
  let asked = chapterAsked(question);
  if (asked === null && isFollowUp(question)) {
    // "ask me questions on it" right after "summarise chapter 5"
    const lastQ = [...history].reverse().find((m) => m.role === "user")?.content ?? "";
    asked = chapterAsked(lastQ);
  }
  if (asked === null) return null;

  const { data: chapters } = await sb.from("chapters").select("id, number, title").eq("book_id", bookId)
    .order("number", { ascending: true });
  const list = (chapters ?? []) as { id: string; number: number; title: string }[];
  if (!list.length) return null;
  const range = list.map((c) => `Chapter ${c.number}: ${c.title}`).join("; ");

  let chapter = asked === "last" ? list[list.length - 1] : list.find((c) => c.number === asked);
  let note = "";
  if (!chapter && typeof asked === "number" && asked >= 1 && asked <= list.length) {
    chapter = list[asked - 1];
    note = `This app includes ${range}. The student said "chapter ${asked}"; treat it as the chapter in position ` +
      `${asked} here, which is Chapter ${chapter.number}: ${chapter.title}. Say this in one short sentence first.`;
  }
  if (!chapter) {
    return { note: `The student asked about a chapter that is not in this app. The app includes: ${range}. ` +
      `Tell them which chapters they can ask about.`, text: "", sources: [] } as ChapterContext;
  }

  const { data: topics } = await sb.from("topics")
    .select("id, number, title, summary, learning_objectives, key_terms")
    .eq("chapter_id", chapter.id).order("sort_order", { ascending: true });
  const { data: chunks } = await sb.from("chunks").select("id, topic_id, page, content, seq")
    .eq("chapter_id", chapter.id).order("seq", { ascending: true }).limit(500);

  const sources: Passage[] = [];
  const parts: string[] = [];
  for (const t of (topics ?? []) as Record<string, unknown>[]) {
    const objectives = ((t.learning_objectives as string[]) ?? []).join("; ");
    const terms = ((t.key_terms as { term: string; definition: string }[]) ?? [])
      .map((k) => `${k.term}: ${k.definition}`).join("; ");
    parts.push(`--- Source: (Ch. ${chapter.number} · ${t.number} ${t.title}) ---\n` +
      `Section summary: ${t.summary ?? ""}\n` + (objectives ? `Learning objectives: ${objectives}\n` : "") +
      (terms ? `Key terms: ${terms}` : ""));
    const first = ((chunks ?? []) as Record<string, unknown>[]).find((c) => c.topic_id === t.id);
    if (first) {
      sources.push({
        chunk_id: first.id as number, chapter_id: chapter.id, topic_id: t.id as string, chapter_number: chapter.number,
        chapter_title: chapter.title, topic_number: t.number as string, topic_title: t.title as string,
        page: first.page as number, content: first.content as string,
      });
    }
  }
  return { note, text: `Outline of Chapter ${chapter.number}: ${chapter.title}\n\n${parts.join("\n\n")}`, sources };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
    });
    const { data: { user } } = await sb.auth.getUser();
    if (!user) return json({ error: "not signed in" }, 401);

    const { chat_id, question } = await req.json();
    if (!chat_id || !question?.trim()) return json({ error: "chat_id and question are required" }, 400);

    const { data: chat } = await sb.from("chats").select("id, user_id, book_id, title, summary, books(title)").eq("id", chat_id).single();
    if (!chat || chat.user_id !== user.id) return json({ error: "chat not found" }, 404);
    const bookTitle = (chat.books as unknown as { title: string })?.title ?? "the book";

    const { data: recent } = await sb.from("messages").select("role, content").eq("chat_id", chat_id)
      .order("id", { ascending: false }).limit(HISTORY);
    const history: Msg[] = (recent ?? []).reverse();

    const chap = await chapterContext(sb, chat.book_id, question, history);
    const hits = await findPassages(sb, chat.book_id, question, history);
    // Whole-chapter questions: the outline leads, plus a few passages for detail.
    const passages = chap ? [...chap.sources, ...hits.slice(0, chap.sources.length ? 3 : 6)] : hits;

    const system =
      `You are Sage, a warm study buddy for US high-school students, answering about the textbook "${bookTitle}".\n` +
      `Rules:\n- Use ONLY the book passages given with the question. Never use outside knowledge.\n` +
      `- If the passages don't answer it, say: "The book doesn't cover that." and suggest what the book does cover nearby.\n` +
      `- Write simply and clearly, 2 short paragraphs or a few bullet points at most. Use **bold** for key terms. Never use emojis.\n` +
      `- Never write passage numbers like "[1]" or "Passage 2". End with the source, copied exactly from the "Source:" line of the passage you used, e.g. (Ch. 4 · 4.2 Prokaryotic Cells).\n` +
      `- For a chapter summary, go through its sections in order with a short bullet each, using the chapter outline.\n` +
      `- Students often misspell words; work out what they meant from the book's terms.\n` +
      `- Use the conversation so far to understand follow-ups like "explain that again".\n` +
      `- Questions about this chat itself (what the student asked earlier, their name, what you explained) are answered directly from the conversation and its summary, without saying the book doesn't cover it and without a source.` +
      (chat.summary ? `\nSummary of the earlier conversation: ${chat.summary}` : "");

    const searchText = (chap ? hits.slice(0, chap.sources.length ? 3 : 6) : hits)
      .map((p) => `--- Source: (Ch. ${p.chapter_number} · ${p.topic_number} ${p.topic_title}) ---\n${p.content}`).join("\n\n");
    const context = [
      chap?.note ? `Note: ${chap.note}` : "",
      chap?.text ?? "",
      searchText,
    ].filter(Boolean).join("\n\n") || "(no matching passages found)";
    const msgs: Msg[] = [
      ...history.map((m) => ({ role: m.role === "user" ? "user" : "assistant", content: m.content })),
      { role: "user", content: `Passages:\n${context}\n\nQuestion: ${question}` },
    ];

    let answer: string, model: string;
    try {
      ({ text: answer, model } = await firstThatAnswers(system, msgs, chap ? 1000 : 700));
    } catch (e) {
      // Nothing saved: the app falls back to its offline answerer.
      return json({ error: "ai_unavailable", detail: String(e), passages }, 503);
    }
    // "(Source: (Ch. 4 · 4.2 X))", "(Source: Ch. ...)" or "Source: (Ch. ...)" → "(Ch. 4 · 4.2 X)"
    answer = answer.replace(/\(?Source:\s*\(?(Ch\.[^)]*)\)?\)?/g, "($1)");
    answer = answer.replace(/\s*\(Source:\s*\)/g, "").trim();

    const top = passages[0];
    const base = { chat_id, user_id: user.id, book_id: chat.book_id, chapter_id: top?.chapter_id ?? null, topic_id: top?.topic_id ?? null };
    const sources = passages.slice(0, 3);
    const { error: insErr } = await sb.from("messages").insert([
      { ...base, role: "user", content: question, sources: [] },
      { ...base, role: "assistant", content: answer, sources },
    ]);
    if (insErr) return json({ error: insErr.message }, 500);

    // Housekeeping, best effort: a title on the first question, and the rolling summary every 10 messages.
    const housekeeping = async () => {
      if (history.length === 0) {
        try {
          const { text } = await firstThatAnswers("Reply with only a 3-6 word title, no quotes.", [
            { role: "user", content: question },
          ], 30);
          await sb.from("chats").update({ title: text.replace(/["*]/g, "").slice(0, 60) }).eq("id", chat_id);
        } catch { /* keep default */ }
        return;
      }
      // Count every message of the chat (history above is capped at the last 10).
      const { count } = await sb.from("messages").select("id", { count: "exact", head: true }).eq("chat_id", chat_id);
      if (!count || count % 10 !== 0) return;
      try {
        const convo = [...history, { role: "user", content: question }, { role: "assistant", content: answer }]
          .map((m) => `${m.role}: ${m.content}`).join("\n");
        const { text } = await firstThatAnswers(
          "Update the running summary of this study chat in under 120 words. Keep the student's name and what they first asked about, then the topics asked, what was explained, and open questions.",
          [{ role: "user", content: `Old summary: ${chat.summary || "(none)"}\n\nRecent turns:\n${convo}` }], 250);
        await sb.from("chats").update({ summary: text }).eq("id", chat_id);
      } catch { /* keep old summary */ }
    };
    // Runs in the background after the reply. The first question waits briefly for its title,
    // so the app shows it as soon as the answer arrives.
    const job = housekeeping();
    // deno-lint-ignore no-explicit-any
    const rt = (globalThis as any).EdgeRuntime;
    if (!rt?.waitUntil) await job;
    else {
      rt.waitUntil(job);
      // Wait up to 4 s for the title, never longer (a slow title must not delay the answer much).
      if (history.length === 0) await Promise.race([job, new Promise((r) => setTimeout(r, 4000))]);
    }

    return json({ answer, sources, model });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
