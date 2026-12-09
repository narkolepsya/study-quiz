begin;
-- A deliberate departure or host removal frees the round barrier.
-- Deleting a membership cascades its answers; the confirmation UI makes this explicit.
create or replace function public.leave_study_room(p_room uuid,p_member uuid)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype; successor uuid;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or not public.is_room_member(p_room) or r.mode<>'collaborative' or r.status='finished' then raise exception 'Sala no disponible'; end if;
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
revoke all on function public.leave_study_room(uuid,uuid) from public,anon;
grant execute on function public.leave_study_room(uuid,uuid) to authenticated;
commit;
