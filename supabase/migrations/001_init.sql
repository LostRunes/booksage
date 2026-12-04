-- BookSage schema. Run once in Supabase → SQL Editor → New query → Run.
-- Safe to re-run: it drops and recreates BookSage's own objects only.

create extension if not exists vector with schema extensions;

-- ---------- clean slate (BookSage objects only) ----------
drop table if exists public.messages, public.chats, public.quiz_attempts, public.topic_progress,
  public.study_tasks, public.questions, public.chunks, public.topics, public.chapters, public.books,
  public.profiles cascade;
drop function if exists public.handle_new_user() cascade;

-- ---------- people ----------
create table public.profiles (
  id           uuid primary key references auth.users on delete cascade,
  full_name    text not null default 'Learner',
  role         text not null default 'student' check (role in ('student','teacher')),
  avatar_emoji text not null default '🌱',
  theme        text not null default 'matcha',
  xp           int  not null default 0,
  streak       int  not null default 0,
  last_active  date,
  exam_name    text,
  exam_date    date,
  created_at   timestamptz not null default now()
);

-- ---------- content: book → chapter → topic → chunks (context) + questions ----------
create table public.books (
  id          uuid primary key default gen_random_uuid(),
  slug        text unique not null,
  title       text not null,
  subject     text not null,                 -- Science / History / Civics
  grade_band  text,
  publisher   text,
  authors     text,
  license     text,
  source_url  text,
  description text,
  cover_emoji text default '📘',
  color       text default '#89D385',
  sort_order  int  default 0,
  created_at  timestamptz not null default now()
);

create table public.chapters (
  id       uuid primary key default gen_random_uuid(),
  book_id  uuid not null references public.books on delete cascade,
  number   int  not null,
  title    text not null,
  summary  text,
  unique (book_id, number)
);

create table public.topics (
  id                  uuid primary key default gen_random_uuid(),
  book_id             uuid not null references public.books on delete cascade,
  chapter_id          uuid not null references public.chapters on delete cascade,
  number              text not null,           -- "4.2"
  sort_order          int  not null default 0,
  title               text not null,
  summary             text,
  learning_objectives jsonb not null default '[]',
  key_terms           jsonb not null default '[]',   -- [{term, definition}]
  est_minutes         int  default 10,
  source_url          text,
  content             text not null,           -- full section text (reader view)
  unique (chapter_id, number)
);

-- Retrieval passages (~800 chars, overlapping). The AI answers only from these.
create table public.chunks (
  id         bigserial primary key,
  book_id    uuid not null references public.books on delete cascade,
  chapter_id uuid not null references public.chapters on delete cascade,
  topic_id   uuid not null references public.topics on delete cascade,
  seq        int  not null,
  page       int,
  content    text not null,
  fts        tsvector generated always as (to_tsvector('english', content)) stored,
  embedding  extensions.vector(384)            -- filled later by the embed function
);
create index chunks_book_idx on public.chunks (book_id);
create index chunks_fts_idx  on public.chunks using gin (fts);
create index chunks_emb_idx  on public.chunks using hnsw (embedding extensions.vector_cosine_ops);

create table public.questions (
  id          uuid primary key default gen_random_uuid(),
  book_id     uuid not null references public.books on delete cascade,
  chapter_id  uuid not null references public.chapters on delete cascade,
  topic_id    uuid not null references public.topics on delete cascade,
  kind        text not null check (kind in ('mcq','true_false','short')),
  prompt      text not null,
  options     jsonb not null default '[]',
  answer      text not null,
  explanation text,
  difficulty  int  not null default 1 check (difficulty between 1 and 3),
  sort_order  int  not null default 0
);
create index questions_topic_idx on public.questions (topic_id);

-- ---------- per-student activity ----------
create table public.topic_progress (
  user_id    uuid not null references public.profiles on delete cascade,
  topic_id   uuid not null references public.topics on delete cascade,
  status     text not null default 'reading' check (status in ('reading','done')),
  updated_at timestamptz not null default now(),
  primary key (user_id, topic_id)
);

create table public.quiz_attempts (
  id          bigserial primary key,
  user_id     uuid not null references public.profiles on delete cascade,
  question_id uuid not null references public.questions on delete cascade,
  book_id     uuid references public.books on delete cascade,
  chapter_id  uuid references public.chapters on delete cascade,
  given       text,
  is_correct  boolean not null,
  created_at  timestamptz not null default now()
);

create table public.study_tasks (               -- the "quest log"
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles on delete cascade,
  title      text not null,
  book_id    uuid references public.books on delete set null,
  due_on     date not null default current_date,
  minutes    int default 30,
  done       boolean not null default false,
  created_at timestamptz not null default now()
);

-- ---------- AI chats (history + short-term memory) ----------
create table public.chats (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles on delete cascade,
  book_id    uuid not null references public.books on delete cascade,
  title      text not null default 'New chat',
  summary    text not null default '',          -- rolling summary of older turns
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index chats_user_idx on public.chats (user_id, updated_at desc);

create table public.messages (
  id         bigserial primary key,
  chat_id    uuid not null references public.chats on delete cascade,
  user_id    uuid not null references public.profiles on delete cascade,
  role       text not null check (role in ('user','assistant')),
  content    text not null,
  book_id    uuid references public.books on delete cascade,
  chapter_id uuid references public.chapters on delete set null,
  topic_id   uuid references public.topics on delete set null,
  sources    jsonb not null default '[]',      -- [{chunk_id, chapter, topic, page, snippet}]
  created_at timestamptz not null default now()
);
create index messages_chat_idx on public.messages (chat_id, id);

-- ---------- helpers ----------
create or replace function public.is_teacher() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'teacher');
$$;

-- New user (email or Google) → profile row. Google puts the name in full_name / name.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, role, avatar_emoji)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name',
             split_part(new.email, '@', 1), 'Learner'),
    case when new.raw_user_meta_data->>'role' = 'teacher' then 'teacher' else 'student' end,
    coalesce(new.raw_user_meta_data->>'avatar_emoji', '🌱')
  )
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Profiles for users that existed before this script.
insert into public.profiles (id, full_name, role, avatar_emoji)
select u.id,
       coalesce(u.raw_user_meta_data->>'full_name', u.raw_user_meta_data->>'name', split_part(u.email,'@',1)),
       case when u.raw_user_meta_data->>'role' = 'teacher' then 'teacher' else 'student' end,
       coalesce(u.raw_user_meta_data->>'avatar_emoji', '🌱')
from auth.users u
on conflict (id) do nothing;

-- Students cannot promote themselves to teacher.
create or replace function public.guard_role() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  -- auth.uid() is null in the SQL editor; service_role is the admin key. Both may change roles.
  if new.role <> old.role and auth.uid() is not null and coalesce(auth.role(), '') <> 'service_role' then
    new.role := old.role;
  end if;
  return new;
end $$;
create trigger profiles_guard_role before update on public.profiles
  for each row execute function public.guard_role();

-- Keep chats.updated_at fresh when a message arrives.
create or replace function public.touch_chat() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.chats set updated_at = now() where id = new.chat_id;
  return new;
end $$;
create trigger messages_touch_chat after insert on public.messages
  for each row execute function public.touch_chat();

-- ---------- RLS ----------
alter table public.profiles       enable row level security;
alter table public.books          enable row level security;
alter table public.chapters       enable row level security;
alter table public.topics         enable row level security;
alter table public.chunks         enable row level security;
alter table public.questions      enable row level security;
alter table public.topic_progress enable row level security;
alter table public.quiz_attempts  enable row level security;
alter table public.study_tasks    enable row level security;
alter table public.chats          enable row level security;
alter table public.messages       enable row level security;

create policy "own or teacher reads profiles" on public.profiles for select to authenticated
  using (id = auth.uid() or public.is_teacher());
create policy "update own profile" on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

create policy "read books"     on public.books     for select to authenticated using (true);
create policy "read chapters"  on public.chapters  for select to authenticated using (true);
create policy "read topics"    on public.topics    for select to authenticated using (true);
create policy "read chunks"    on public.chunks    for select to authenticated using (true);
create policy "read questions" on public.questions for select to authenticated using (true);

create policy "own progress" on public.topic_progress for all to authenticated
  using (user_id = auth.uid() or public.is_teacher()) with check (user_id = auth.uid());
create policy "own attempts" on public.quiz_attempts for all to authenticated
  using (user_id = auth.uid() or public.is_teacher()) with check (user_id = auth.uid());
create policy "own tasks" on public.study_tasks for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

create policy "read own chats or teacher" on public.chats for select to authenticated
  using (user_id = auth.uid() or public.is_teacher());
create policy "write own chats" on public.chats for insert to authenticated with check (user_id = auth.uid());
create policy "update own chats" on public.chats for update to authenticated using (user_id = auth.uid());
create policy "delete own chats" on public.chats for delete to authenticated using (user_id = auth.uid());

create policy "read own messages or teacher" on public.messages for select to authenticated
  using (user_id = auth.uid() or public.is_teacher());
create policy "write own messages" on public.messages for insert to authenticated
  with check (user_id = auth.uid()
              and exists (select 1 from public.chats c where c.id = chat_id and c.user_id = auth.uid()));

-- ---------- retrieval ----------
-- Keyword search (works now, no embeddings needed). Falls back to OR-matching if AND finds nothing.
create or replace function public.search_passages(p_book uuid, p_query text, p_limit int default 5)
returns table (chunk_id bigint, chapter_id uuid, topic_id uuid, chapter_number int, chapter_title text,
               topic_number text, topic_title text, page int, content text, rank real)
language plpgsql stable security invoker set search_path = public as $$
declare q tsquery;
begin
  q := websearch_to_tsquery('english', p_query);
  if not exists (select 1 from chunks c where c.book_id = p_book and c.fts @@ q) then
    select to_tsquery('english', string_agg(lexeme, ' | ')) into q
    from unnest(to_tsvector('english', p_query)) as t(lexeme);
  end if;
  if q is null then return; end if;
  return query
    select c.id, c.chapter_id, c.topic_id, ch.number, ch.title, t.number, t.title, c.page, c.content,
           ts_rank_cd(c.fts, q)::real
    from chunks c
    join chapters ch on ch.id = c.chapter_id
    join topics t on t.id = c.topic_id
    where c.book_id = p_book and c.fts @@ q
    order by 10 desc
    limit p_limit;
end $$;

-- Vector search (used once embeddings are filled in).
create or replace function public.match_chunks(query_embedding extensions.vector(384), p_book uuid, match_count int default 5)
returns table (chunk_id bigint, chapter_id uuid, topic_id uuid, page int, content text, similarity float)
language sql stable security invoker set search_path = public, extensions as $$
  select c.id, c.chapter_id, c.topic_id, c.page, c.content, 1 - (c.embedding <=> query_embedding)
  from chunks c
  where c.book_id = p_book and c.embedding is not null
  order by c.embedding <=> query_embedding
  limit match_count;
$$;

-- ---------- XP / streak ----------
create or replace function public.award_xp(p_amount int) returns public.profiles
language plpgsql security definer set search_path = public as $$
declare p public.profiles;
begin
  update profiles set
    xp = xp + greatest(0, least(p_amount, 100)),
    streak = case when last_active = current_date then streak
                  when last_active = current_date - 1 then streak + 1
                  else 1 end,
    last_active = current_date
  where id = auth.uid()
  returning * into p;
  return p;
end $$;

-- ---------- teacher dashboard ----------
create or replace function public.dash_overview()
returns table (total_questions bigint, active_students bigint, total_chats bigint, quiz_attempts bigint, quiz_accuracy numeric)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query select
    (select count(*) from messages where role = 'user'),
    (select count(distinct user_id) from messages where role = 'user'),
    (select count(*) from chats),
    (select count(*) from quiz_attempts),
    (select round(100.0 * avg(case when is_correct then 1 else 0 end), 1) from quiz_attempts);
end $$;

create or replace function public.dash_questions_per_book()
returns table (book_id uuid, title text, color text, questions bigint, students bigint)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query
    select b.id, b.title, b.color, count(m.id), count(distinct m.user_id)
    from books b left join messages m on m.book_id = b.id and m.role = 'user'
    group by b.id order by b.sort_order;
end $$;

create or replace function public.dash_questions_per_chapter(p_book uuid)
returns table (chapter_number int, chapter_title text, questions bigint, students bigint)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query
    select ch.number, ch.title, count(m.id), count(distinct m.user_id)
    from chapters ch left join messages m on m.chapter_id = ch.id and m.role = 'user'
    where ch.book_id = p_book
    group by ch.id order by ch.number;
end $$;

create or replace function public.dash_activity(p_days int default 14)
returns table (day date, questions bigint)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query
    select d::date, count(m.id)
    from generate_series(current_date - (p_days - 1), current_date, interval '1 day') d
    left join messages m on m.role = 'user' and m.created_at::date = d::date
    group by d order by d;
end $$;

create or replace function public.dash_top_students(p_limit int default 5)
returns table (user_id uuid, full_name text, avatar_emoji text, questions bigint, xp int, favourite_book text)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query
    select p.id, p.full_name, p.avatar_emoji, count(m.id), p.xp,
      (select b.title from messages m2 join books b on b.id = m2.book_id
        where m2.user_id = p.id and m2.role = 'user' group by b.title order by count(*) desc limit 1)
    from profiles p left join messages m on m.user_id = p.id and m.role = 'user'
    where p.role = 'student'
    group by p.id order by count(m.id) desc, p.xp desc limit p_limit;
end $$;

create or replace function public.dash_recent_questions(p_limit int default 20)
returns table (message_id bigint, chat_id uuid, student text, book text, chapter text, question text, created_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query
    select m.id, m.chat_id, p.full_name, b.title,
           case when ch.id is null then null else 'Ch. ' || ch.number || ': ' || ch.title end,
           m.content, m.created_at
    from messages m
    join profiles p on p.id = m.user_id
    join books b on b.id = m.book_id
    left join chapters ch on ch.id = m.chapter_id
    where m.role = 'user'
    order by m.created_at desc limit p_limit;
end $$;

grant execute on all functions in schema public to authenticated;
