begin;
create table if not exists public.study_round_countdown(room_id uuid primary key references public.rooms on delete cascade,question_id text not null,deadline timestamptz not null);
alter table public.study_round_countdown enable row level security;
revoke all on public.study_round_countdown from public,anon,authenticated;
-- Internal helper: callers serialize using the room lock; never trust a browser clock.
create or replace function public.evaluate_study_countdown(p_room uuid)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype; q text; n integer; votes integer; due timestamptz;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or r.mode<>'collaborative' or r.status<>'active' then return; end if;
 q:=r.quiz->r.current_question->>'id';
 select count(*) into n from public.room_members where room_id=p_room and not spectator;
 select count(*) into votes from public.room_members m where m.room_id=p_room and not m.spectator and exists(select 1 from public.study_round_ready s where s.room_id=p_room and s.question_id=q and s.user_id=m.user_id) and exists(select 1 from public.room_answers a where a.room_id=p_room and a.question_id=q and a.user_id=m.user_id);
 if n=0 or votes<=n/2 then delete from public.study_round_countdown where room_id=p_room; return; end if;
 select deadline into due from public.study_round_countdown where room_id=p_room and question_id=q;
 if votes=n or (due is not null and due<=clock_timestamp()) then
   delete from public.study_round_countdown where room_id=p_room;
   delete from public.study_round_ready where room_id=p_room and question_id=q;
   if r.current_question+1=jsonb_array_length(r.quiz) then update public.rooms set status='finished' where id=p_room;
   else update public.rooms set current_question=current_question+1 where id=p_room; end if;
 elsif due is null then
   insert into public.study_round_countdown values(p_room,q,clock_timestamp()+interval '30 seconds') on conflict(room_id) do update set question_id=excluded.question_id,deadline=excluded.deadline;
   update public.rooms set host_id=host_id where id=p_room;
 end if;
end; $$;
revoke all on function public.evaluate_study_countdown(uuid) from public,anon,authenticated;
create or replace function public.tick_study_countdown(p_room uuid,p_expected integer,p_question text)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or not public.is_room_member(p_room) or r.mode<>'collaborative' or r.status<>'active' then return; end if;
 if r.current_question<>p_expected or r.quiz->r.current_question->>'id' is distinct from p_question then return; end if;
 perform public.evaluate_study_countdown(p_room);
end; $$;
revoke all on function public.tick_study_countdown(uuid,integer,text) from public,anon;
grant execute on function public.tick_study_countdown(uuid,integer,text) to authenticated;
create or replace function public.study_room_progress(p_room uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare r public.rooms%rowtype; n integer; ids jsonb; ready jsonb; q text;
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 select * into r from public.rooms where id=p_room and mode in ('collaborative','competitive');
 if not found then raise exception 'Room unavailable'; end if;
 q:=r.quiz->r.current_question->>'id';
 select count(*) into n from public.room_members where room_id=p_room and not spectator;
 select coalesce(jsonb_agg(m.user_id order by m.user_id),'[]'::jsonb) into ids from public.room_members m where m.room_id=p_room and not m.spectator and exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=q);
 select coalesce(jsonb_agg(m.user_id order by m.user_id),'[]'::jsonb) into ready from public.room_members m where m.room_id=p_room and not m.spectator and exists(select 1 from public.study_round_ready s where s.room_id=p_room and s.user_id=m.user_id and s.question_id=q) and exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=q);
 return jsonb_build_object('members',n,'answered',jsonb_array_length(ids),'answered_ids',ids,'ready_ids',ready,'deadline',(select deadline from public.study_round_countdown where room_id=p_room and question_id=q),'server_now',clock_timestamp());
end; $$;
create or replace function public.confirm_study_round(p_room uuid,p_expected integer,p_question text)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or not public.is_room_member(p_room) or r.mode not in ('collaborative','competitive') or r.status<>'active' then raise exception 'Sala no disponible'; end if;
 if not exists(select 1 from public.room_members where room_id=p_room and user_id=auth.uid() and not spectator) then raise exception 'Modo espectador'; end if;
 if r.current_question<>p_expected or (r.quiz->r.current_question->>'id') is distinct from p_question then raise exception 'La pregunta cambió'; end if;
 if exists(select 1 from public.room_members m where m.room_id=p_room and not m.spectator and not exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=p_question)) then raise exception 'Todavía faltan respuestas'; end if;
 insert into public.study_round_ready(room_id,question_id,user_id) values(p_room,p_question,auth.uid()) on conflict do nothing;
 if r.mode='collaborative' then perform public.evaluate_study_countdown(p_room); return; end if;
 if not exists(select 1 from public.room_members m where m.room_id=p_room and not m.spectator and not exists(select 1 from public.study_round_ready s where s.room_id=p_room and s.user_id=m.user_id and s.question_id=p_question)) then
   if r.current_question+1=jsonb_array_length(r.quiz) then update public.rooms set status='finished',quiz=case when r.mode='competitive' then (select quiz from public.competitive_banks where room_id=p_room) else r.quiz end where id=p_room;
   else update public.rooms set current_question=current_question+1 where id=p_room; end if;
 end if;
end; $$;
-- Clear obsolete deadlines on host navigation, finish, or automatic advance.
create or replace function public.clear_study_countdown_on_move()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.current_question<>old.current_question or new.status<>old.status then delete from public.study_round_countdown where room_id=new.id; end if;
 return new;
end; $$;
revoke all on function public.clear_study_countdown_on_move() from public,anon,authenticated;
drop trigger if exists study_countdown_on_move on public.rooms;
create trigger study_countdown_on_move after update on public.rooms for each row execute function public.clear_study_countdown_on_move();
commit;
