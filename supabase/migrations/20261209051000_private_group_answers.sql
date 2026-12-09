begin;
-- Other members' submissions are readable only after the session ends.
drop policy if exists "Collaborative members read answers" on public.room_answers;
create policy "Collaborative members read answers" on public.room_answers for select to authenticated
using (public.is_room_member(room_id) and exists(select 1 from public.rooms r where r.id=room_id and r.mode='collaborative' and r.status='finished'));
-- Counts expose progress, not answers. Membership is verified server-side.
create or replace function public.study_room_progress(p_room uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype; n integer; a integer;
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 select * into r from public.rooms where id=p_room;
 if not found then raise exception 'Room unavailable'; end if;
 select count(*) into n from public.room_members where room_id=p_room;
 select count(*) into a from public.room_answers where room_id=p_room and question_id=r.quiz->r.current_question->>'id';
 return jsonb_build_object('members',n,'answered',a);
end; $$;
revoke all on function public.study_room_progress(uuid) from public,anon;
grant execute on function public.study_room_progress(uuid) to authenticated;
-- Host must wait for every registered member before advancing or completing.
create or replace function public.advance_study_room(p_room uuid,p_expected integer,p_status text)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or r.host_id<>auth.uid() or r.mode<>'collaborative' then raise exception 'Not authorized'; end if;
 if r.current_question<>p_expected then raise exception 'Question changed'; end if;
 if r.status='waiting' and p_status='active' then
 update public.rooms set status='active' where id=p_room;
 elsif r.status='active' and p_status in ('active','finished') then
 if exists(select 1 from public.room_members m where m.room_id=p_room and not exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=r.quiz->r.current_question->>'id')) then raise exception 'Todavía faltan respuestas de participantes.'; end if;
 if p_status='active' and r.current_question+1<jsonb_array_length(r.quiz) then update public.rooms set current_question=current_question+1 where id=p_room;
 elsif p_status='finished' and r.current_question+1=jsonb_array_length(r.quiz) then update public.rooms set status='finished' where id=p_room;
 else raise exception 'Invalid transition'; end if;
 else raise exception 'Invalid transition'; end if;
end; $$;
commit;