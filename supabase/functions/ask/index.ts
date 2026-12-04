// BookSage "ask": answers a student's question ONLY from the stored book passages.
// Flow: verify user → load chat + last 10 messages + rolling summary → retrieve passages
// → ask the AI (Groq first, then Gemini/Gemma; the first model that answers wins) → save both messages.
// If every model fails, it returns 503 and saves nothing; the app then answers with its
// own offline algorithm (lib/data/local_answerer.dart), so the student still gets an answer.
import { createClient } from "jsr:@supabase/supabase-js@2";

const GROQ_KEY = Deno.env.get("GROQ_API_KEY") ?? "";
const GEMINI_KEY = Deno.env.get("GEMINI_API_KEY") ?? "";
// Groq is fastest (under 1 s); Gemini and Gemma are the backups if Groq is down or rate-limited.
const MODELS = [
  ...(GROQ_KEY ? ["groq:openai/gpt-oss-120b", "groq:qwen/qwen3.8-27b", "groq:openai/gpt-oss-20b"] : []),
  ...(GEMINI_KEY ? ["gemini-flash-lite-latest", "gemini-3.1-flash-lite", "gemma-4-26b-a4b-it"] : []),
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
  return withTimeout(12000, async (signal) => {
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
  return withTimeout(15000, async (signal) => {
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

async function firstThatAnswers(system: string, msgs: Msg[], maxTokens = 700) {
  const errors: string[] = [];
  for (const m of MODELS) {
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

    const passages = await findPassages(sb, chat.book_id, question, history);

    const system =
      `You are Sage, a warm study buddy for US high-school students, answering about the textbook "${bookTitle}".\n` +
      `Rules:\n- Use ONLY the book passages given with the question. Never use outside knowledge.\n` +
      `- If the passages don't answer it, say: "The book doesn't cover that." and suggest what the book does cover nearby.\n` +
      `- Write simply and clearly, 2 short paragraphs or a few bullet points at most. Use **bold** for key terms. Never use emojis.\n` +
      `- Never write passage numbers like "[1]" or "Passage 2". End with the source, copied exactly from the "Source:" line of the passage you used, e.g. (Ch. 4 · 4.2 Prokaryotic Cells).\n` +
      `- Use the conversation so far to understand follow-ups like "explain that again".` +
      (chat.summary ? `\nSummary of the earlier conversation: ${chat.summary}` : "");

    const context = passages.length
      ? passages.map((p) => `--- Source: (Ch. ${p.chapter_number} · ${p.topic_number} ${p.topic_title}) ---\n${p.content}`).join("\n\n")
      : "(no matching passages found)";
    const msgs: Msg[] = [
      ...history.map((m) => ({ role: m.role === "user" ? "user" : "assistant", content: m.content })),
      { role: "user", content: `Passages:\n${context}\n\nQuestion: ${question}` },
    ];

    let answer: string, model: string;
    try {
      ({ text: answer, model } = await firstThatAnswers(system, msgs));
    } catch (e) {
      // Nothing saved: the app falls back to its offline answerer.
      return json({ error: "ai_unavailable", detail: String(e), passages }, 503);
    }
    // "(Source: (Ch. 4 · 4.2 X))", "(Source: Ch. ...)" or "Source: (Ch. ...)" → "(Ch. 4 · 4.2 X)"
    answer = answer.replace(/\(?Source:\s*\(?(Ch\.[^)]*)\)?\)?/g, "($1)");

    const top = passages[0];
    const base = { chat_id, user_id: user.id, book_id: chat.book_id, chapter_id: top?.chapter_id ?? null, topic_id: top?.topic_id ?? null };
    const sources = passages.slice(0, 3);
    const { error: insErr } = await sb.from("messages").insert([
      { ...base, role: "user", content: question, sources: [] },
      { ...base, role: "assistant", content: answer, sources },
    ]);
    if (insErr) return json({ error: insErr.message }, 500);

    // Housekeeping, best effort: title on the first question, rolling summary every 10 messages.
    const total = history.length + 2;
    if (history.length === 0) {
      try {
        const { text } = await firstThatAnswers("Reply with only a 3-6 word title, no quotes.", [
          { role: "user", content: question },
        ], 30);
        await sb.from("chats").update({ title: text.replace(/["*]/g, "").slice(0, 60) }).eq("id", chat_id);
      } catch { /* keep default */ }
    } else if (total % 10 === 0) {
      try {
        const convo = [...history, { role: "user", content: question }, { role: "assistant", content: answer }]
          .map((m) => `${m.role}: ${m.content}`).join("\n");
        const { text } = await firstThatAnswers(
          "Update the running summary of this study chat in under 120 words: topics asked, what was explained, open questions.",
          [{ role: "user", content: `Old summary: ${chat.summary || "(none)"}\n\nRecent turns:\n${convo}` }], 250);
        await sb.from("chats").update({ summary: text }).eq("id", chat_id);
      } catch { /* keep old summary */ }
    }

    return json({ answer, sources, model });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
