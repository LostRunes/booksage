-- BookSage 005: fixes found in review.
--
-- 1. The teacher dashboard only counts students. Teachers can use Ask Sage and quizzes too,
--    and their own questions were showing up as student activity.
-- 2. XP, streak and last_active can only change through award_xp(), which now pays at most
--    20 XP per call and 300 XP per day. Before this, the "update own profile" policy let a
--    student set their own XP with a plain API call.
--
-- Safe to run again if an earlier version of this file was already run.

-- ---------- 1. dashboard: students only ----------
create or replace function public.dash_overview()
returns table (total_questions bigint, active_students bigint, total_chats bigint, quiz_attempts bigint, quiz_accuracy numeric)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query
    with s as (select id from profiles where role = 'student'),
         q as (select m.* from messages m join s on s.id = m.user_id where m.role = 'user'),
         a as (select qa.* from quiz_attempts qa join s on s.id = qa.user_id)
    select
      (select count(*) from q),
      (select count(distinct user_id) from q),
      (select count(*) from chats c join s on s.id = c.user_id),
      (select count(*) from a),
      (select round(100.0 * avg(case when is_correct then 1 else 0 end), 1) from a);
end $$;

create or replace function public.dash_questions_per_book()
returns table (book_id uuid, title text, color text, questions bigint, students bigint)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query
    select b.id, b.title, b.color, count(m.id), count(distinct m.user_id)
    from books b
    left join (messages m join profiles p on p.id = m.user_id and p.role = 'student')
           on m.book_id = b.id and m.role = 'user'
    group by b.id order by b.sort_order;
end $$;

create or replace function public.dash_questions_per_chapter(p_book uuid)
returns table (chapter_number int, chapter_title text, questions bigint, students bigint)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_teacher() then raise exception 'teachers only'; end if;
  return query
    select ch.number, ch.title, count(m.id), count(distinct m.user_id)
    from chapters ch
    left join (messages m join profiles p on p.id = m.user_id and p.role = 'student')
           on m.chapter_id = ch.id and m.role = 'user'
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
    left join (messages m join profiles p on p.id = m.user_id and p.role = 'student')
           on m.role = 'user' and m.created_at::date = d::date
    group by d order by d;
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
    join profiles p on p.id = m.user_id and p.role = 'student'
    join books b on b.id = m.book_id
    left join chapters ch on ch.id = m.chapter_id
    where m.role = 'user'
    order by m.created_at desc limit p_limit;
end $$;

-- ---------- 2. XP only through award_xp(), at most 300 XP a day ----------
alter table public.profiles
  add column if not exists xp_day   date,
  add column if not exists xp_today int not null default 0;

create or replace function public.guard_stats() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (new.xp is distinct from old.xp or new.streak is distinct from old.streak
      or new.last_active is distinct from old.last_active
      or new.xp_day is distinct from old.xp_day or new.xp_today is distinct from old.xp_today)
     and auth.uid() is not null
     and coalesce(auth.role(), '') <> 'service_role'
     and coalesce(current_setting('booksage.awarding', true), '') <> 'on' then
    new.xp := old.xp;
    new.streak := old.streak;
    new.last_active := old.last_active;
    new.xp_day := old.xp_day;
    new.xp_today := old.xp_today;
  end if;
  return new;
end $$;
revoke all on function public.guard_stats() from public, anon, authenticated;

drop trigger if exists profiles_guard_stats on public.profiles;
create trigger profiles_guard_stats before update on public.profiles
  for each row execute function public.guard_stats();

-- One call pays at most 20 XP (the biggest real award, finishing a topic), and at most 300 a day,
-- so calling it in a loop can't inflate the teacher's leaderboard.
create or replace function public.award_xp(p_amount int) returns public.profiles
language plpgsql security definer set search_path = public as $$
declare p public.profiles; v_today int; v_add int;
begin
  select * into p from profiles where id = auth.uid() for update;
  if not found then return null; end if;
  v_today := case when p.xp_day = current_date then p.xp_today else 0 end;
  v_add := least(greatest(0, least(p_amount, 20)), greatest(0, 300 - v_today));
  perform set_config('booksage.awarding', 'on', true);
  update profiles set
    xp = xp + v_add,
    xp_today = v_today + v_add,
    xp_day = current_date,
    streak = case when last_active = current_date then streak
                  when last_active = current_date - 1 then streak + 1
                  else 1 end,
    last_active = current_date
  where id = auth.uid()
  returning * into p;
  perform set_config('booksage.awarding', '', true);
  return p;
end $$;

grant execute on function public.award_xp(int) to authenticated;
grant execute on function public.dash_overview() to authenticated;
grant execute on function public.dash_questions_per_book() to authenticated;
grant execute on function public.dash_questions_per_chapter(uuid) to authenticated;
grant execute on function public.dash_activity(int) to authenticated;
grant execute on function public.dash_recent_questions(int) to authenticated;
