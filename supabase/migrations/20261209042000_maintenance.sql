begin;
alter table public.rooms add column last_activity_at timestamptz not null default now();
create index rooms_activity_idx on public.rooms(last_activity_at);
create index rooms_host_idx on public.rooms(host_id);
create function public.touch_room_activity() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_table_name='rooms' then new.last_activity_at=now(); return new; end if;
 update public.rooms set last_activity_at=now() where id=new.room_id and last_activity_at<now()-interval '5 minutes';
 return new;
end; $$;
revoke all on function public.touch_room_activity() from public,anon,authenticated;
create trigger room_activity_on_update before update on public.rooms for each row execute function public.touch_room_activity();
create trigger room_activity_on_join after insert on public.room_members for each row execute function public.touch_room_activity();
create trigger room_activity_on_answer after insert on public.room_answers for each row execute function public.touch_room_activity();
create function public.limit_room_creation() returns trigger language plpgsql security definer set search_path='' as $$
begin
 perform pg_advisory_xact_lock(hashtextextended(new.host_id::text, 18572));
 if (select count(*) from public.rooms where host_id=new.host_id and status in ('waiting','active'))>=5 then
 raise exception 'Ya tienes cinco salas abiertas. Finaliza una o espera su caducidad.';
 end if;
 return new;
end; $$;
revoke all on function public.limit_room_creation() from public,anon,authenticated;
create trigger room_creation_limit before insert on public.rooms for each row execute function public.limit_room_creation();
create function public.cleanup_study_rooms() returns integer language plpgsql security definer set search_path='' as $$
declare n integer;
begin
 delete from public.rooms where (status in ('waiting','active') and last_activity_at<now()-interval '48 hours') or (status='finished' and last_activity_at<now()-interval '7 days');
 get diagnostics n=row_count;return n;
end; $$;
revoke all on function public.cleanup_study_rooms() from public,anon,authenticated;
grant execute on function public.cleanup_study_rooms() to service_role;
create function public.study_usage_snapshot() returns jsonb language sql security definer set search_path='' as $$
 select jsonb_build_object(
 'day',coalesce((select units from public.study_ai_usage where bucket='day:'||to_char(now() at time zone 'UTC','YYYY-MM-DD')),0),
 'month',coalesce((select units from public.study_ai_usage where bucket='month:'||to_char(now() at time zone 'UTC','YYYY-MM')),0),
 'dayLimit',30,'monthLimit',200,
 'waiting',(select count(*) from public.rooms where status='waiting'),
 'active',(select count(*) from public.rooms where status='active'),
 'finished',(select count(*) from public.rooms where status='finished'),
 'members',(select count(*) from public.room_members),
 'answers',(select count(*) from public.room_answers),
 'quizBytes',coalesce((select sum(pg_column_size(quiz)) from public.rooms),0)
 );
$$;
revoke all on function public.study_usage_snapshot() from public,anon,authenticated;
grant execute on function public.study_usage_snapshot() to service_role;
commit;