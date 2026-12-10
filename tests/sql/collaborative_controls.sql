reset role;
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
select set_config('test.collab',public.create_study_room('Collaborative controls','[{"id":"a","type":"single","prompt":"A?","options":["A","B"],"correct":0},{"id":"b","type":"single","prompt":"B?","options":["A","B"],"correct":1}]'::jsonb,'Host')::text,false);
select set_config('test.collab_code',(select code from public.rooms where id=current_setting('test.collab')::uuid),false);
select public.advance_study_room(current_setting('test.collab')::uuid,0,'active');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',false);
select public.join_collaborative_room(current_setting('test.collab_code'),'Guest','#C6B9EF',false);
select public.skip_study_question(current_setting('test.collab')::uuid,0,'a');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',false);
select public.join_collaborative_room(current_setting('test.collab_code'),'Viewer','#C6B9EF',true);
do $$ begin
 if (public.study_room_progress(current_setting('test.collab')::uuid)->>'members')::int<>2 then raise exception 'Spectator counted';end if;
 begin perform public.skip_study_question(current_setting('test.collab')::uuid,0,'a');raise exception 'Unexpected skip';exception when raise_exception then if sqlerrm='Unexpected skip' then raise;end if;end;
 begin perform public.navigate_collaborative_room(current_setting('test.collab')::uuid,0,1);raise exception 'Unexpected navigation';exception when raise_exception then if sqlerrm='Unexpected navigation' then raise;end if;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
select public.submit_study_answer(current_setting('test.collab')::uuid,'a','0'::jsonb,null);
select public.navigate_collaborative_room(current_setting('test.collab')::uuid,0,1);
select public.navigate_collaborative_room(current_setting('test.collab')::uuid,1,0);
do $$ begin if (select current_question from public.rooms where id=current_setting('test.collab')::uuid)<>0 then raise exception 'Back failed';end if;end $$;
select public.leave_study_room(current_setting('test.collab')::uuid,'00000000-0000-4000-8000-000000000002');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',false);
do $$ begin
 begin perform public.join_study_room(current_setting('test.collab_code'),'Guest');raise exception 'Unexpected rejoin';exception when raise_exception then if sqlerrm='Unexpected rejoin' then raise;end if;end;
end $$;
reset role;
