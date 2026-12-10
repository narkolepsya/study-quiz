begin;
-- Only collaborative members who have locked their answer (or joined as spectators)
-- can read other submissions for the current round. Competitive RLS remains unchanged.
create or replace function public.can_read_collaborative_submissions(p_room uuid,p_question text)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(
   select 1 from public.rooms r join public.room_members m on m.room_id=r.id and m.user_id=auth.uid()
   where r.id=p_room and r.mode='collaborative' and r.status='active'
     and r.quiz->r.current_question->>'id'=p_question
     and (m.spectator or exists(select 1 from public.room_answers a where a.room_id=r.id and a.user_id=m.user_id and a.question_id=p_question))
 );
$$;
revoke all on function public.can_read_collaborative_submissions(uuid,text) from public,anon;
grant execute on function public.can_read_collaborative_submissions(uuid,text) to authenticated;
drop policy if exists "Submitted collaborative members read current answers" on public.room_answers;
create policy "Submitted collaborative members read current answers" on public.room_answers for select to authenticated
using (public.can_read_collaborative_submissions(room_id,question_id));
commit;
