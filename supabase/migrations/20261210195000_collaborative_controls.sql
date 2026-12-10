begin;
alter table public.room_members add column if not exists spectator boolean not null default false;
create table if not exists public.study_room_removed(room_id uuid references public.rooms on delete cascade,user_id uuid not null,primary key(room_id,user_id));
alter table public.study_room_removed enable row level security;
revoke all on public.study_room_removed from public,anon,authenticated;
create or replace function public.join_collaborative_room(p_code text,p_display_name text,p_color text,p_spectator boolean default false)
returns uuid language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 if auth.uid() is null then raise exception 'No autorizado'; end if;
 select * into r from public.rooms where upper(code)=upper(p_code) and mode='collaborative' and status in ('waiting','active') for update;
 if not found then raise exception 'Sala colaborativa no disponible'; end if;
 if exists(select 1 from public.study_room_removed where room_id=r.id and user_id=auth.uid()) then raise exception 'El anfitrión te retiró de esta sala'; end if;
 if exists(select 1 from public.room_members where room_id=r.id and user_id=auth.uid()) then return r.id; end if;
 if (select count(*) from public.room_members where room_id=r.id)>=30 then raise exception 'Sala llena'; end if;
 insert into public.room_members(room_id,user_id,display_name,color,spectator) values(r.id,auth.uid(),p_display_name,p_color,coalesce(p_spectator,false));
 update public.rooms set host_id=host_id where id=r.id;
 return r.id;
end; $$;
-- Keep the legacy join entry point, but route collaborative rooms through the same checks.
do $$ begin
 if to_regprocedure('public.join_study_room_legacy_controls(text,text,text)') is null then
   alter function public.join_study_room(text,text,text) rename to join_study_room_legacy_controls;
 end if;
end $$;
revoke all on function public.join_study_room_legacy_controls(text,text,text) from public,anon,authenticated;
create or replace function public.join_study_room(p_code text,p_display_name text,p_color text default '#C6B9EF')
returns uuid language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null then raise exception 'No autorizado'; end if;
 if exists(select 1 from public.rooms where upper(code)=upper(p_code) and mode='collaborative') then
  return public.join_collaborative_room(p_code,p_display_name,p_color,false);
 end if;
 return public.join_study_room_legacy_controls(p_code,p_display_name,p_color);
end; $$;
revoke all on function public.join_study_room(text,text,text) from public,anon;
grant execute on function public.join_study_room(text,text,text) to authenticated;
create or replace function public.skip_study_question(p_room uuid,p_expected integer,p_question text)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or r.mode<>'collaborative' or r.status<>'active' or not exists(select 1 from public.room_members where room_id=p_room and user_id=auth.uid() and not spectator) then raise exception 'No autorizado'; end if;
 if r.current_question<>p_expected or r.quiz->r.current_question->>'id' is distinct from p_question then raise exception 'La pregunta cambió'; end if;
 insert into public.room_answers(room_id,user_id,question_id,answer) values(p_room,auth.uid(),p_question,'null'::jsonb) on conflict do nothing;
end; $$;
create or replace function public.navigate_collaborative_room(p_room uuid,p_expected integer,p_target integer)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or r.host_id<>auth.uid() or r.mode<>'collaborative' or r.status<>'active' then raise exception 'No autorizado'; end if;
 if r.current_question<>p_expected or p_target is null or p_target<0 or p_target>jsonb_array_length(r.quiz) or abs(p_target-p_expected)<>1 then raise exception 'Cambio inválido'; end if;
 delete from public.study_round_ready where room_id=p_room;
 if p_target=jsonb_array_length(r.quiz) then update public.rooms set status='finished' where id=p_room;
 else update public.rooms set current_question=p_target where id=p_room; end if;
end; $$;
revoke all on function public.join_collaborative_room(text,text,text,boolean),public.skip_study_question(uuid,integer,text),public.navigate_collaborative_room(uuid,integer,integer) from public,anon;
grant execute on function public.join_collaborative_room(text,text,text,boolean),public.skip_study_question(uuid,integer,text),public.navigate_collaborative_room(uuid,integer,integer) to authenticated;
create or replace function public.submit_study_answer(p_room uuid,p_question text,p_answer jsonb,p_justification text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare r public.rooms%rowtype; q jsonb; t text; n integer;
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 select * into r from public.rooms where id=p_room for share;
 if not found or r.status <> 'active' or r.mode not in ('collaborative','competitive') then raise exception 'Room not active'; end if;
 if not exists(select 1 from public.room_members where room_id=p_room and user_id=auth.uid() and not spectator) then raise exception 'Modo espectador'; end if;
 q:=r.quiz->r.current_question;
 if q->>'id' is distinct from p_question then raise exception 'Question changed'; end if;
 if p_answer is null or jsonb_typeof(p_answer)='null' or octet_length(p_answer::text)>32768 or char_length(coalesce(p_justification,''))>8000 then raise exception 'Invalid answer'; end if;
 t:=coalesce(q->>'type','single');
 if t='development' then
 if jsonb_typeof(p_answer)<>'string' or length(trim(p_answer#>>'{}'))=0 then raise exception 'Written answer required'; end if;
 elsif t='numeric' then
 if jsonb_typeof(p_answer)<>'number' then raise exception 'Number required'; end if;
 elsif t='multiple' then
 if jsonb_typeof(p_answer)<>'array' then raise exception 'Selection required'; end if;
 n:=jsonb_array_length(q->'options');
 if jsonb_array_length(p_answer)=0 or jsonb_array_length(p_answer)>n or exists(select 1 from jsonb_array_elements(p_answer) a where jsonb_typeof(a)<>'number' or a::text !~ '^[0-9]+$' or (a::text)::numeric>=n) or (select count(distinct a) from jsonb_array_elements(p_answer) a)<>jsonb_array_length(p_answer) then raise exception 'Invalid selection'; end if;
 else
 n:=jsonb_array_length(q->'options');
 if jsonb_typeof(p_answer)<>'number' or p_answer::text !~ '^[0-9]+$' or (p_answer::text)::numeric>=n then raise exception 'Invalid selection'; end if;
 end if;
 if t<>'development' and q#>>'{justification,required}'='true' and length(trim(coalesce(p_justification,'')))=0 then raise exception 'Justification required'; end if;
 insert into public.room_answers(room_id,user_id,question_id,answer,justification)
 values(p_room,auth.uid(),p_question,p_answer,p_justification) on conflict do nothing;
end; $$;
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
 return jsonb_build_object('members',n,'answered',jsonb_array_length(ids),'answered_ids',ids,'ready_ids',ready);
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
 if not exists(select 1 from public.room_members m where m.room_id=p_room and not m.spectator and not exists(select 1 from public.study_round_ready s where s.room_id=p_room and s.user_id=m.user_id and s.question_id=p_question)) then
   if r.current_question+1=jsonb_array_length(r.quiz) then update public.rooms set status='finished',quiz=case when r.mode='competitive' then (select quiz from public.competitive_banks where room_id=p_room) else r.quiz end where id=p_room;
   else update public.rooms set current_question=current_question+1 where id=p_room; end if;
 end if;
end; $$;
create or replace function public.study_round_revealed(p_room uuid,p_question text)
returns boolean language sql stable security definer set search_path='' as $$
 select coalesce((select
   r.status='finished' or
   (r.status='active' and exists (
     select 1 from jsonb_array_elements(r.quiz) with ordinality q(v,i)
     where q.v->>'id'=p_question and q.i<=r.current_question+1
   ) and not exists (
     select 1 from public.room_members m where m.room_id=r.id and not m.spectator
     and not exists(select 1 from public.room_answers a where a.room_id=r.id and a.user_id=m.user_id and a.question_id=p_question)
   ))
 from public.rooms r where r.id=p_room and r.mode in ('collaborative','competitive') and auth.uid() is not null and public.is_room_member(r.id)),false);
$$;

create or replace function public.leave_study_room(p_room uuid,p_member uuid)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype; successor uuid;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or not public.is_room_member(p_room) or r.mode not in ('collaborative','competitive') or r.status='finished' then raise exception 'Sala no disponible'; end if;
 if p_member is null or (p_member<>auth.uid() and r.host_id<>auth.uid()) then raise exception 'No autorizado'; end if;
 if not exists(select 1 from public.room_members where room_id=p_room and user_id=p_member) then raise exception 'Participante no encontrado'; end if;
 if p_member=r.host_id then
   select user_id into successor from public.room_members where room_id=p_room and user_id<>p_member order by spectator,joined_at,user_id limit 1;
   if successor is null then delete from public.rooms where id=p_room; return; end if;
   update public.room_members set spectator=false where room_id=p_room and user_id=successor;
   update public.rooms set host_id=successor where id=p_room;
 end if;
 if r.mode='collaborative' and p_member<>auth.uid() then insert into public.study_room_removed values(p_room,p_member) on conflict do nothing; end if;
 delete from public.room_members where room_id=p_room and user_id=p_member;
 -- Notify current members through the existing rooms publication.
 update public.rooms set host_id=host_id where id=p_room;
end; $$;
commit;
