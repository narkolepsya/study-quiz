begin;
create table public.saved_room_quizzes (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 name text not null check(char_length(name) between 1 and 100),
 quiz jsonb not null check(jsonb_typeof(quiz)='array' and jsonb_array_length(quiz) between 1 and 200 and octet_length(quiz::text)<=1048576),
 fingerprint text not null,
 question_count integer generated always as (jsonb_array_length(quiz)) stored,
 created_at timestamptz not null default now(),
 unique(owner_id,fingerprint)
);
alter table public.saved_room_quizzes enable row level security;
revoke all on public.saved_room_quizzes from public,anon,authenticated;
grant select,delete on public.saved_room_quizzes to authenticated;
create policy "Owners read saved quizzes" on public.saved_room_quizzes for select to authenticated using(owner_id=(select auth.uid()));
create policy "Owners delete saved quizzes" on public.saved_room_quizzes for delete to authenticated using(owner_id=(select auth.uid()));
create or replace function public.save_room_quiz(p_room uuid,p_name text)
returns uuid language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); questions jsonb; fp text; existing uuid; title text:=btrim(p_name);
begin
 if uid is null or not public.is_room_member(p_room) then raise exception 'Sala no disponible'; end if;
 if title is null or char_length(title) not between 1 and 100 then raise exception 'Nombre inválido'; end if;
 select quiz into questions from public.rooms where id=p_room;
 if questions is null then raise exception 'Sala no disponible'; end if;
 if jsonb_typeof(questions) is distinct from 'array' or jsonb_array_length(questions) not between 1 and 200 or octet_length(questions::text)>1048576 then raise exception 'Cuestionario inválido'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(uid::text, 23891));
 fp:=pg_catalog.md5(questions::text);
 select id into existing from public.saved_room_quizzes where owner_id=uid and fingerprint=fp;
 if found then return existing; end if;
 if (select count(*) from public.saved_room_quizzes where owner_id=uid)>=20 then raise exception 'Límite de 20 cuestionarios guardados. Elimina alguno antes de guardar otro.'; end if;
 insert into public.saved_room_quizzes(owner_id,name,quiz,fingerprint) values(uid,title,questions,fp) returning id into existing;
 return existing;
end; $$;
revoke all on function public.save_room_quiz(uuid,text) from public,anon;
grant execute on function public.save_room_quiz(uuid,text) to authenticated;
commit;
