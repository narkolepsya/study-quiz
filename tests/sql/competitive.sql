-- Run only against disposable fixture.
set role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
select set_config('test.room',public.create_competitive_room('Test competitive','[{"id":"one","type":"multiple","prompt":"Select two","options":["A","B","C"],"correct":[0,2],"feedback":"private","subject":"Test","unit":"Test","difficulty":"intermedia"},{"id":"two","type":"numeric","prompt":"1+1","correct":2,"model":"private","subject":"Test","unit":"Test","difficulty":"intermedia"}]'::jsonb,'Host')::text,false);
select set_config('test.code',(select code from public.rooms where id=current_setting('test.room')::uuid),false);
do $$
declare rid uuid:=current_setting('test.room')::uuid;
begin
 if (select quiz->0 ? 'correct' from public.rooms where id=rid) is distinct from false then raise exception 'Masked quiz leak';end if;
 if has_table_privilege(current_user,'public.competitive_banks','select') then raise exception 'Private bank readable';end if;
 begin perform public.competitive_round_solution(rid,'one');raise exception 'Unexpected reveal';exception when raise_exception then if sqlerrm='Unexpected reveal' then raise;end if;end;
 begin perform public.save_room_quiz(rid,'Leak');raise exception 'Unexpected save';exception when raise_exception then if sqlerrm='Unexpected save' then raise;end if;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000003',false);
do $$ begin
 if exists(select 1 from public.rooms where id=current_setting('test.room')::uuid) then raise exception 'Outsider sees private room';end if;
 begin perform public.competitive_round_solution(current_setting('test.room')::uuid,'one');raise exception 'Unexpected outsider reveal';exception when raise_exception then if sqlerrm='Unexpected outsider reveal' then raise;end if;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',false);
select public.join_study_room(current_setting('test.code'),'Guest');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
select public.advance_study_room(current_setting('test.room')::uuid,0,'active');
select public.submit_study_answer(current_setting('test.room')::uuid,'one','[0,2]');
do $$ begin
 begin perform public.advance_study_room(current_setting('test.room')::uuid,0,'active');raise exception 'Unexpected advance';exception when raise_exception then if sqlerrm='Unexpected advance' then raise;end if;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',false);
do $$ begin
 if exists(select 1 from public.room_answers where room_id=current_setting('test.room')::uuid) then raise exception 'Other answer leaked before barrier';end if;
 begin perform public.competitive_round_solution(current_setting('test.room')::uuid,'one');raise exception 'Unexpected early reveal';exception when raise_exception then if sqlerrm='Unexpected early reveal' then raise;end if;end;
end $$;
select public.submit_study_answer(current_setting('test.room')::uuid,'one','[2,0]');
do $$
declare rid uuid:=current_setting('test.room')::uuid;
begin
 if (select count(*) from public.room_answers where room_id=rid)<>2 then raise exception 'Round answers not revealed';end if;
 if public.competitive_round_solution(rid,'one')#>'{question,correct}' is distinct from '[0,2]'::jsonb then raise exception 'Incorrect solution';end if;
 begin perform public.competitive_round_solution(rid,'two');raise exception 'Unexpected future reveal';exception when raise_exception then if sqlerrm='Unexpected future reveal' then raise;end if;end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
select public.confirm_study_round(current_setting('test.room')::uuid,0,'one');
do $$ begin
 if (select current_question from public.rooms where id=current_setting('test.room')::uuid)<>0 then raise exception 'Advanced before all confirmations';end if;
 if jsonb_array_length(public.study_room_progress(current_setting('test.room')::uuid)->'ready_ids')<>1 then raise exception 'Readiness not recorded';end if;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',false);
select public.confirm_study_round(current_setting('test.room')::uuid,0,'one');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);

select public.submit_study_answer(current_setting('test.room')::uuid,'two','2');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',false);
select public.submit_study_answer(current_setting('test.room')::uuid,'two','2');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
select public.confirm_study_round(current_setting('test.room')::uuid,1,'two');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000002',false);
select public.confirm_study_round(current_setting('test.room')::uuid,1,'two');
select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-000000000001',false);
do $$ begin
 if (select quiz->1->'correct' from public.rooms where id=current_setting('test.room')::uuid) is distinct from '2'::jsonb then raise exception 'Final solution not published';end if;
end $$;
select public.save_room_quiz(current_setting('test.room')::uuid,'Saved competitive');
-- Collaborative behavior remains available.
select set_config('test.collab',public.create_study_room('Test collaborative','[{"id":"a","type":"single","prompt":"A?","options":["A","B"],"correct":0}]','Host')::text,false);
select public.advance_study_room(current_setting('test.collab')::uuid,0,'active');
select public.submit_study_answer(current_setting('test.collab')::uuid,'a','0');
select public.confirm_study_round(current_setting('test.collab')::uuid,0,'a');
do $$ begin
 if (select status from public.rooms where id=current_setting('test.collab')::uuid)<>'finished' then raise exception 'Collaborative regression';end if;
end $$;
reset role;
select 'Competitive and collaborative database checks passed' as result;
