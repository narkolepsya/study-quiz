begin;
-- Competitive solutions are not stored in the public room row until completion.
create table public.competitive_banks(
 room_id uuid primary key references public.rooms(id) on delete cascade,
 author_id uuid not null,
 quiz jsonb not null check(jsonb_typeof(quiz)='array' and jsonb_array_length(quiz) between 1 and 200 and octet_length(quiz::text)<=1048576)
);
alter table public.competitive_banks enable row level security;
revoke all on public.competitive_banks from public,anon,authenticated;
-- No client SELECT policy; only security-definer functions below can read it.
create or replace function public.create_competitive_room(p_name text,p_quiz jsonb,p_display_name text,p_color text default '#C6B9EF')
returns uuid language plpgsql security definer set search_path='' as $$
declare rid uuid; masked jsonb; q jsonb; typ text; n integer; a jsonb;
begin
 if auth.uid() is null then raise exception 'Not authorized'; end if;
 if jsonb_typeof(p_quiz) is distinct from 'array' then raise exception 'Banco inválido'; end if;
 if jsonb_array_length(p_quiz) not between 1 and 200 or octet_length(p_quiz::text)>1048576 then raise exception 'Banco inválido'; end if;
 if (select count(distinct x->>'id') from jsonb_array_elements(p_quiz) x)<>jsonb_array_length(p_quiz) then raise exception 'Identificadores inválidos'; end if;
 for q in select value from jsonb_array_elements(p_quiz) loop
  typ:=q->>'type';
  if typ is null or typ not in ('single','multiple','tf','tf-reason','numeric') or coalesce(q->>'id','')='' or coalesce(q->>'prompt','')='' then raise exception 'El competitivo requiere preguntas de corrección objetiva'; end if;
  if q ? 'points' and (jsonb_typeof(q->'points') is distinct from 'number' or (q->>'points')::numeric<=0) then raise exception 'Puntaje inválido'; end if;
  if typ='numeric' then
   if jsonb_typeof(q->'correct') is distinct from 'number' or (q ? 'tolerance' and (jsonb_typeof(q->'tolerance') is distinct from 'number' or (q->>'tolerance')::numeric<0)) then raise exception 'Solución numérica inválida'; end if;
  else
   if jsonb_typeof(q->'options') is distinct from 'array' then raise exception 'Alternativas inválidas'; end if;
   n:=jsonb_array_length(q->'options');
   if n<2 then raise exception 'Alternativas inválidas'; end if;
   if typ='multiple' then
    if jsonb_typeof(q->'correct') is distinct from 'array' then raise exception 'Solución inválida'; end if;
    if jsonb_array_length(q->'correct') not between 1 and n or (select count(distinct v) from jsonb_array_elements(q->'correct') v)<>jsonb_array_length(q->'correct') then raise exception 'Solución inválida'; end if;
    for a in select value from jsonb_array_elements(q->'correct') loop
     if jsonb_typeof(a) is distinct from 'number' or a::text !~ '^[0-9]+$' or a::text::numeric>=n then raise exception 'Solución inválida'; end if;
    end loop;
   elsif jsonb_typeof(q->'correct') is distinct from 'number' or (q->'correct')::text !~ '^[0-9]+$' or (q->>'correct')::numeric>=n then raise exception 'Solución inválida';
   end if;
  end if;
 end loop;
 -- Whitelist rather than blacklist: unknown/custom solution keys are never copied.
 select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
  'id',v->'id','subject',v->'subject','unit',v->'unit','difficulty',v->'difficulty','type',v->'type','points',v->'points','prompt',v->'prompt','options',v->'options','code',v->'code','promptDiagram',v->'promptDiagram','justification',case when v#>>'{justification,required}'='true' then jsonb_build_object('required',true,'prompt',v#>'{justification,prompt}') else null end
 )) order by i) into masked from jsonb_array_elements(p_quiz) with ordinality x(v,i);
 -- Reuse authenticated creation, limits, invitation codes and initial membership.
 rid:=public.create_study_room(p_name,masked,p_display_name,p_color);
 insert into public.competitive_banks(room_id,author_id,quiz) values(rid,auth.uid(),p_quiz);
 update public.rooms set mode='competitive' where id=rid;
 return rid;
end; $$;
revoke all on function public.create_competitive_room(text,jsonb,text,text) from public,anon;
grant execute on function public.create_competitive_room(text,jsonb,text,text) to authenticated;
create or replace function public.competitive_round_solution(p_room uuid,p_question text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare r public.rooms%rowtype; bank public.competitive_banks%rowtype; answer jsonb;
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 select * into r from public.rooms where id=p_room and mode='competitive';
 if not found or not public.study_round_revealed(p_room,p_question) then raise exception 'La ronda todavía no se ha revelado'; end if;
 select * into bank from public.competitive_banks where room_id=p_room;
 select v into answer from jsonb_array_elements(bank.quiz) v where v->>'id'=p_question;
 if answer is null then raise exception 'Pregunta inválida'; end if;
 return jsonb_build_object('question',answer,'author',bank.author_id);
end; $$;
revoke all on function public.competitive_round_solution(uuid,text) from public,anon;
grant execute on function public.competitive_round_solution(uuid,text) to authenticated;
create or replace function public.submit_study_answer(p_room uuid,p_question text,p_answer jsonb,p_justification text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare r public.rooms%rowtype; q jsonb; t text; n integer;
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 select * into r from public.rooms where id=p_room for share;
 if not found or r.status <> 'active' or r.mode not in ('collaborative','competitive') then raise exception 'Room not active'; end if;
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
create or replace function public.advance_study_room(p_room uuid,p_expected integer,p_status text)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or r.host_id<>auth.uid() or r.mode not in ('collaborative','competitive') then raise exception 'Not authorized'; end if;
 if r.current_question<>p_expected then raise exception 'Question changed'; end if;
 if r.status='waiting' and p_status='active' then
 update public.rooms set status='active' where id=p_room;
 elsif r.status='active' and p_status in ('active','finished') then
 if exists(select 1 from public.room_members m where m.room_id=p_room and not exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=r.quiz->r.current_question->>'id')) then raise exception 'Todavía faltan respuestas de participantes.'; end if;
 if p_status='active' and r.current_question+1<jsonb_array_length(r.quiz) then update public.rooms set current_question=current_question+1 where id=p_room;
 elsif p_status='finished' and r.current_question+1=jsonb_array_length(r.quiz) then
 if r.mode='competitive' then update public.rooms set status='finished',quiz=(select quiz from public.competitive_banks where room_id=p_room) where id=p_room;
 else update public.rooms set status='finished' where id=p_room; end if;
 else raise exception 'Invalid transition'; end if;
 else raise exception 'Invalid transition'; end if;
end; $$;
create or replace function public.study_round_revealed(p_room uuid,p_question text)
returns boolean language sql stable security definer set search_path='' as $$
 select coalesce((select
   r.status='finished' or
   (r.status='active' and exists (
     select 1 from jsonb_array_elements(r.quiz) with ordinality q(v,i)
     where q.v->>'id'=p_question and q.i<=r.current_question+1
   ) and not exists (
     select 1 from public.room_members m where m.room_id=r.id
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
   select user_id into successor from public.room_members where room_id=p_room and user_id<>p_member order by joined_at,user_id limit 1;
   if successor is null then delete from public.rooms where id=p_room; return; end if;
   update public.rooms set host_id=successor where id=p_room;
 end if;
 delete from public.room_members where room_id=p_room and user_id=p_member;
 -- Notify current members through the existing rooms publication.
 update public.rooms set host_id=host_id where id=p_room;
end; $$;
create or replace function public.replace_room_quiz(p_room uuid,p_quiz jsonb)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or r.host_id<>auth.uid() or r.status<>'waiting' or r.mode<>'collaborative' then raise exception 'Solo el anfitrión puede cambiar el cuestionario antes de empezar.'; end if;
 if jsonb_typeof(p_quiz) is distinct from 'array' then raise exception 'Banco inválido'; end if;
 if jsonb_array_length(p_quiz) not between 1 and 200 or octet_length(p_quiz::text)>1048576 then raise exception 'Banco demasiado grande o vacío'; end if;
 if exists(select 1 from jsonb_array_elements(p_quiz) q where jsonb_typeof(q) is distinct from 'object' or coalesce(q->>'id','')='' or coalesce(q->>'prompt','')='') or (select count(distinct q->>'id') from jsonb_array_elements(p_quiz) q)<>jsonb_array_length(p_quiz) then raise exception 'Preguntas inválidas'; end if;
 update public.rooms set quiz=p_quiz where id=p_room;
end; $$;
create or replace function public.save_room_quiz(p_room uuid,p_name text)
returns uuid language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); questions jsonb; fp text; existing uuid; title text:=btrim(p_name);
begin
 if uid is null or not public.is_room_member(p_room) then raise exception 'Sala no disponible'; end if;
 if title is null or char_length(title) not between 1 and 100 then raise exception 'Nombre inválido'; end if;
 select quiz into questions from public.rooms where id=p_room and (mode='collaborative' or status='finished');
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
-- Existing grants and RLS policies remain. The round helper now checks both modes.
create or replace function public.study_room_progress(p_room uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare r public.rooms%rowtype; n integer; ids jsonb; ready jsonb; q text;
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 select * into r from public.rooms where id=p_room and mode in ('collaborative','competitive');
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
 if not found or auth.uid() is null or not public.is_room_member(p_room) or r.mode not in ('collaborative','competitive') or r.status<>'active' then raise exception 'Sala no disponible'; end if;
 if r.current_question<>p_expected or (r.quiz->r.current_question->>'id') is distinct from p_question then raise exception 'La pregunta cambió'; end if;
 if exists(select 1 from public.room_members m where m.room_id=p_room and not exists(select 1 from public.room_answers a where a.room_id=p_room and a.user_id=m.user_id and a.question_id=p_question)) then raise exception 'Todavía faltan respuestas'; end if;
 insert into public.study_round_ready(room_id,question_id,user_id) values(p_room,p_question,auth.uid()) on conflict do nothing;
 if not exists(select 1 from public.room_members m where m.room_id=p_room and not exists(select 1 from public.study_round_ready s where s.room_id=p_room and s.user_id=m.user_id and s.question_id=p_question)) then
   if r.current_question+1=jsonb_array_length(r.quiz) then update public.rooms set status='finished',quiz=case when r.mode='competitive' then (select quiz from public.competitive_banks where room_id=p_room) else r.quiz end where id=p_room;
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
 if not found or auth.uid() is null or r.host_id<>auth.uid() or r.mode not in ('collaborative','competitive') then raise exception 'Not authorized'; end if;
 if r.current_question<>p_expected then raise exception 'Question changed'; end if;
 if r.status='waiting' and p_status='active' then update public.rooms set status='active' where id=p_room;
 else raise exception 'Cada participante debe confirmar el avance'; end if;
end; $$;


commit;
