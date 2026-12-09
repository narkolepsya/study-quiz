begin;
-- Only collaborative rooms: all members intentionally have access to solutions.
create function public.advance_study_room(p_room uuid, p_expected integer, p_status text)
returns void language plpgsql security definer set search_path = '' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or r.host_id <> auth.uid() or r.mode <> 'collaborative' then raise exception 'Not authorized'; end if;
 if r.current_question <> p_expected then raise exception 'Question changed'; end if;
 if r.status='waiting' and p_status='active' then
 update public.rooms set status='active' where id=p_room;
 elsif r.status='active' and p_status='active' and r.current_question+1 < jsonb_array_length(r.quiz) then
 update public.rooms set current_question=current_question+1 where id=p_room;
 elsif r.status='active' and p_status='finished' then
 update public.rooms set status='finished' where id=p_room;
 else raise exception 'Invalid transition'; end if;
end; $$;
create function public.submit_study_answer(p_room uuid,p_question text,p_answer jsonb,p_justification text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare r public.rooms%rowtype; q jsonb; t text; n integer;
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 select * into r from public.rooms where id=p_room for share;
 if not found or r.status <> 'active' or r.mode <> 'collaborative' then raise exception 'Room not active'; end if;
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
revoke all on function public.advance_study_room(uuid,integer,text), public.submit_study_answer(uuid,text,jsonb,text) from public,anon;
grant execute on function public.advance_study_room(uuid,integer,text), public.submit_study_answer(uuid,text,jsonb,text) to authenticated;
create policy "Collaborative members read answers" on public.room_answers for select to authenticated using (public.is_room_member(room_id) and exists(select 1 from public.rooms r where r.id=room_id and r.mode='collaborative'));
alter publication supabase_realtime add table public.rooms,public.room_answers;
commit;