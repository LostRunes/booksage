-- BookSage 002: school-issued student and teacher IDs.
--
-- Every account (email or Google) must claim one school ID before it can use the app.
-- The ID decides the role: STU-... makes a student, TCH-... a teacher. Each ID can be claimed
-- by one account only. The app never sends a role itself, so nobody can make themselves a teacher.
--
-- Flow:
--   email sign-up : the ID is sent with the sign-up; the trigger claims it at once.
--   Google sign-up: the account starts as 'pending'; the app asks for the ID and calls claim_school_id().

-- ---------- profiles: new 'pending' role + the claimed ID ----------
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('student','teacher','pending'));
alter table public.profiles alter column role set default 'pending';
alter table public.profiles add column if not exists school_id text unique;
alter table public.profiles add column if not exists school text;

-- ---------- the school's ID list ----------
create table if not exists public.school_ids (
  code        text primary key check (code = upper(code)),
  role        text not null check (role in ('student','teacher')),
  full_name   text,                 -- optional: the name the school has on file
  school      text not null default 'Maple Grove High School',
  claimed_by  uuid unique references auth.users on delete set null,
  claimed_at  timestamptz,
  created_at  timestamptz not null default now()
);
alter table public.school_ids enable row level security;
-- No direct access for students; teachers can see the roster. Everything else goes through the functions below.
drop policy if exists "teachers read school ids" on public.school_ids;
create policy "teachers read school ids" on public.school_ids for select to authenticated using (public.is_teacher());

-- ---------- role guard: role changes only through claiming an ID (or by an admin) ----------
create or replace function public.guard_role() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (new.role is distinct from old.role or new.school_id is distinct from old.school_id)
     and auth.uid() is not null
     and coalesce(auth.role(), '') <> 'service_role'
     and coalesce(current_setting('booksage.claiming', true), '') <> 'on' then
    new.role := old.role;
    new.school_id := old.school_id;
    new.school := old.school;
  end if;
  return new;
end $$;

-- ---------- internal: claim a code for a user (not callable from the app) ----------
create or replace function public._claim_school_id(p_user uuid, p_code text) returns text
language plpgsql security definer set search_path = public as $$
declare
  c   public.school_ids;
  cur public.profiles;
begin
  select * into c from public.school_ids where code = upper(trim(p_code)) for update;
  if not found then return 'invalid'; end if;
  if c.claimed_by = p_user then return c.role; end if;          -- already theirs
  if c.claimed_by is not null then return 'taken'; end if;
  select * into cur from public.profiles where id = p_user for update;
  if cur.role <> 'pending' then return 'already_verified'; end if;  -- one ID per account

  update public.school_ids set claimed_by = p_user, claimed_at = now() where code = c.code;
  perform set_config('booksage.claiming', 'on', true);
  update public.profiles
     set role = c.role, school_id = c.code, school = c.school,
         full_name = case when cur.full_name in ('', 'Learner') and c.full_name is not null then c.full_name else cur.full_name end
   where id = p_user;
  perform set_config('booksage.claiming', '', true);
  return c.role;
end $$;
revoke all on function public._claim_school_id(uuid, text) from public, anon, authenticated;

-- ---------- for the app ----------
-- Sign-up form check, before the account exists: 'student' | 'teacher' | 'taken' | 'invalid'.
-- Codes are random (31^6 ≈ 900 million per prefix), so they can't be guessed by trying.
create or replace function public.check_school_id(p_code text) returns text
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select case when claimed_by is null then role else 'taken' end
       from public.school_ids where code = upper(trim(p_code))),
    'invalid');
$$;
grant execute on function public.check_school_id(text) to anon, authenticated;

-- Signed-in 'pending' user (e.g. after Google) claims their ID. Returns the new role, or
-- 'invalid' | 'taken' | 'already_verified'.
create or replace function public.claim_school_id(p_code text) returns text
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  return public._claim_school_id(auth.uid(), p_code);
end $$;
revoke all on function public.claim_school_id(text) from public, anon;
grant execute on function public.claim_school_id(text) to authenticated;

-- ---------- new users: start 'pending'; claim the ID given at sign-up, if any ----------
-- The old version trusted a 'role' sent by the app; that is gone.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name, role, avatar_emoji)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data->>'full_name', ''), new.raw_user_meta_data->>'name',
             split_part(new.email, '@', 1), 'Learner'),
    'pending',
    coalesce(new.raw_user_meta_data->>'avatar_emoji', '🌱')
  )
  on conflict (id) do nothing;
  -- An invalid or taken ID just leaves the account pending; the app then asks again.
  if coalesce(new.raw_user_meta_data->>'school_id', '') <> '' then
    perform public._claim_school_id(new.id, new.raw_user_meta_data->>'school_id');
  end if;
  return new;
end $$;

-- ---------- demo IDs ----------
insert into public.school_ids (code, role, full_name) values
  ('STU-BADGYN', 'student', 'Maya Johnson'),
  ('STU-MA96ET', 'student', 'Leo Martinez'),
  ('STU-VYMFXW', 'student', 'Ava Chen'),
  ('TCH-PVM7E9', 'teacher', 'Ms. Rivera'),
  -- free, for reviewers to create their own accounts
  ('STU-9T69KY', 'student', null), ('STU-Z5VZVM', 'student', null), ('STU-M42AZF', 'student', null),
  ('STU-JK2TQ2', 'student', null), ('STU-K83M6A', 'student', null), ('STU-4FBGH2', 'student', null),
  ('STU-UTJDAS', 'student', null), ('STU-Y7U95K', 'student', null), ('STU-CFK9N2', 'student', null),
  ('TCH-BUVY4Q', 'teacher', null), ('TCH-BQRWYQ', 'teacher', null), ('TCH-FY8Q3C', 'teacher', null)
on conflict (code) do nothing;

-- Link the existing demo accounts to their IDs (runs as admin, so the guard lets it through).
update public.school_ids s set claimed_by = u.id, claimed_at = now()
  from auth.users u
 where s.claimed_by is null
   and (s.code, u.email) in (('STU-BADGYN','student@booksage.demo'), ('STU-MA96ET','student2@booksage.demo'),
                             ('STU-VYMFXW','student3@booksage.demo'), ('TCH-PVM7E9','teacher@booksage.demo'));
update public.profiles p set school_id = s.code, school = s.school, role = s.role
  from public.school_ids s where s.claimed_by = p.id and p.school_id is null;
