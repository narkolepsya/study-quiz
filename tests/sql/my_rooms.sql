set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
select set_config('test.delete_room',public.create_study_room('Delete test','[{"id":"a","type":"single","prompt":"A?","options":["A","B"],"correct":0}]'::jsonb,'Host')::text,false);
select set_config('test.delete_code',(select code from public.rooms where id=current_setting('test.delete_room')::uuid),false);
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',false);
select public.join_study_room(current_setting('test.delete_code'),'Guest');
do $$ begin
 begin perform public.delete_owned_study_room(current_setting('test.delete_room')::uuid);raise exception 'Unexpected deletion';exception when raise_exception then if sqlerrm='Unexpected deletion' then raise;end if;end;
 if not exists(select 1 from public.rooms where id=current_setting('test.delete_room')::uuid) then raise exception 'Room missing';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
select public.delete_owned_study_room(current_setting('test.delete_room')::uuid);
reset role;
do $$ begin
 if exists(select 1 from public.rooms where id=current_setting('test.delete_room')::uuid) or exists(select 1 from public.room_members where room_id=current_setting('test.delete_room')::uuid) then raise exception 'Deletion incomplete';end if;
end $$;
