begin;
-- Only membership and answer/ready identifiers are exposed; answers stay under the existing RLS.
create table if not exists public.study_round_ready (
 room_id uuid not null references public.rooms(id) on delete cascade,
 question_id text not null,
 user_id uuid not null,
 primary key(room_id,question_id,user_id)
);
alter table public.study_round_ready enable row level security;
revoke all on public.study_round_ready from public,anon,authenticated;
create or replace function public.study_room_progress(p_room uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare r public.rooms%rowtype; n integer; ids jsonb; ready jsonb; q text;
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 select * into r from public.rooms where id=p_room and mode='collaborative';
 if not found then raise exception 'Room unavailable'; end if;
 q:=r.quiz->r.current_question->>'id';
 select count(*) into n from public.room_members where room_id=p_room;
 select coalesce(jsonb_agg(m.user_id order by m.user_id),'[]'::jsonb) into ids from public.room_members m where m.room_id=p_room and exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=q);
 select coalesce(jsonb_agg(m.user_id order by m.user_id),'[]'::jsonb) into ready from public.room_members m where m.room_id=p_room and exists(select 1 from public.study_round_ready s where s.room_id=p_room and s.user_id=m.user_id and s.question_id=q) and exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=q);
 return jsonb_build_object('members',n,'answered',jsonb_array_length(ids),'answered_ids',ids,'ready_ids',ready);
end; $$;
revoke all on function public.study_room_progress(uuid) from public,anon;
grant execute on function public.study_room_progress(uuid) to authenticated;

-- One confirmation per member and question. Room lock serializes concurrent confirmations.
create or replace function public.confirm_study_round(p_room uuid,p_expected integer,p_question text)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or not public.is_room_member(p_room) or r.mode<>'collaborative' or r.status<>'active' then raise exception 'Sala no disponible'; end if;
 if r.current_question<>p_expected or (r.quiz->r.current_question->>'id') is distinct from p_question then raise exception 'La pregunta cambió'; end if;
 if exists(select 1 from public.room_members m where m.room_id=p_room and not exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=p_question)) then raise exception 'Todavía faltan respuestas'; end if;
 insert into public.study_round_ready(room_id,question_id,user_id) values(p_room,p_question,auth.uid()) on conflict do nothing;
 if not exists(select 1 from public.room_members m where m.room_id=p_room and not exists(select 1 from public.study_round_ready s where s.room_id=p_room and s.user_id=m.user_id and s.question_id=p_question)) then
   if r.current_question+1=jsonb_array_length(r.quiz) then update public.rooms set status='finished' where id=p_room;
   else update public.rooms set current_question=current_question+1 where id=p_room; end if;
 end if;
end; $$;
revoke all on function public.confirm_study_round(uuid,integer,text) from public,anon;
grant execute on function public.confirm_study_round(uuid,integer,text) to authenticated;

-- Legacy host RPC remains available only to start a room.
create or replace function public.advance_study_room(p_room uuid,p_expected integer,p_status text)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or r.host_id<>auth.uid() or r.mode<>'collaborative' then raise exception 'Not authorized'; end if;
 if r.current_question<>p_expected then raise exception 'Question changed'; end if;
 if r.status='waiting' and p_status='active' then update public.rooms set status='active' where id=p_room;
 else raise exception 'Cada participante debe confirmar el avance'; end if;
end; $$;

-- Remove readiness when a participant leaves, including on rejoin.
create or replace function public.clear_study_round_ready_on_leave()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 delete from public.study_round_ready where room_id=old.room_id and user_id=old.user_id;
 return old;
end; $$;
revoke all on function public.clear_study_round_ready_on_leave() from public,anon,authenticated;
drop trigger if exists study_round_ready_on_leave on public.room_members;
create trigger study_round_ready_on_leave after delete on public.room_members for each row execute function public.clear_study_round_ready_on_leave();
commit;
