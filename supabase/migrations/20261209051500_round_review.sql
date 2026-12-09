begin;
-- Avoid recursive RLS: the helper reads counts under its owner, never returns submissions.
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
 from public.rooms r where r.id=p_room and r.mode='collaborative' and auth.uid() is not null and public.is_room_member(r.id)),false);
$$;
revoke all on function public.study_round_revealed(uuid,text) from public,anon;
grant execute on function public.study_round_revealed(uuid,text) to authenticated;
drop policy if exists "Collaborative members read answers" on public.room_answers;
create policy "Collaborative members read answers" on public.room_answers for select to authenticated
using (public.study_round_revealed(room_id,question_id));
commit;