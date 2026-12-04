-- BookSage 003: spelling-tolerant search.
--
-- Students misspell words ("mitocondria", "federlism", "decleration"). Before searching, each
-- word that is not in the book is replaced by the closest word that IS in the book
-- (trigram similarity). The comparison is only against the book's own words, so it fixes
-- typos without inventing unrelated terms.

create extension if not exists pg_trgm with schema extensions;

-- Every distinct word of each book (lower case, 3+ letters) and how many passages use it.
create table if not exists public.book_vocab (
  book_id uuid not null references public.books on delete cascade,
  word    text not null,
  uses    int  not null default 1,
  primary key (book_id, word)
);
create index if not exists book_vocab_trgm on public.book_vocab using gin (word extensions.gin_trgm_ops);
alter table public.book_vocab enable row level security;
drop policy if exists "vocab readable" on public.book_vocab;
create policy "vocab readable" on public.book_vocab for select to authenticated using (true);

-- Rebuild the word list (run after seeding or changing book text).
create or replace function public.refresh_book_vocab() returns int
language plpgsql security definer set search_path = public, extensions as $$
declare b record; n int := 0;
begin
  delete from public.book_vocab;
  for b in select id from public.books loop
    insert into public.book_vocab (book_id, word, uses)
    select b.id, s.word, s.ndoc
      from ts_stat(format(
        $q$select to_tsvector('simple', c.content || ' ' || coalesce(t.title, '')) from public.chunks c
           left join public.topics t on t.id = c.topic_id where c.book_id = %L$q$, b.id)) s
     where length(s.word) >= 3 and s.word ~ '^[a-z][a-z''-]*$';
  end loop;
  select count(*) into n from public.book_vocab;
  return n;
end $$;
revoke all on function public.refresh_book_vocab() from public, anon, authenticated;

-- "how does mitocondria make enrgy" -> "how does mitochondria make energy"
create or replace function public.fix_spelling(p_book uuid, p_query text) returns text
language plpgsql stable security definer set search_path = public, extensions as $$
declare
  w    text;
  best text;
  res  text := '';
begin
  foreach w in array regexp_split_to_array(lower(coalesce(p_query, '')), '[^a-z0-9''-]+') loop
    continue when w = '';
    -- short words and words the book already uses stay as they are
    if length(w) < 4 or w ~ '^[0-9]+$'
       or exists (select 1 from public.book_vocab v where v.book_id = p_book and v.word = w) then
      res := res || ' ' || w;
      continue;
    end if;
    select v.word into best
      from public.book_vocab v
     where v.book_id = p_book
       and v.word % w                                   -- trigram index
       and similarity(v.word, w) >= 0.4
       and abs(length(v.word) - length(w)) <= 3
     order by similarity(v.word, w) desc, v.uses desc
     limit 1;
    res := res || ' ' || coalesce(best, w);
  end loop;
  return trim(res);
end $$;
grant execute on function public.fix_spelling(uuid, text) to authenticated;

-- Search now runs on the spelling-corrected question.
create or replace function public.search_passages(p_book uuid, p_query text, p_limit int default 5)
returns table (chunk_id bigint, chapter_id uuid, topic_id uuid, chapter_number int, chapter_title text,
               topic_number text, topic_title text, page int, content text, rank real)
language plpgsql stable security invoker set search_path = public as $$
declare q tsquery; fixed text;
begin
  fixed := public.fix_spelling(p_book, p_query);
  q := websearch_to_tsquery('english', fixed);
  if not exists (select 1 from chunks c where c.book_id = p_book and c.fts @@ q) then
    select to_tsquery('english', string_agg(lexeme, ' | ')) into q
    from unnest(to_tsvector('english', fixed)) as t(lexeme);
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

select public.refresh_book_vocab() as words_indexed;
