begin;
create or replace function public.delete_owned_study_room(p_room uuid)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 if auth.uid() is null then raise exception 'No autorizado'; end if;
 select * into r from public.rooms where id=p_room for update;
 if not found or r.host_id<>auth.uid() or not public.is_room_member(p_room) then raise exception 'No autorizado'; end if;
 delete from public.rooms where id=p_room;
end; $$;
revoke all on function public.delete_owned_study_room(uuid) from public,anon;
grant execute on function public.delete_owned_study_room(uuid) to authenticated;
commit;
