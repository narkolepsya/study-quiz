begin;
create table public.study_ai_usage (bucket text primary key, units integer not null check(units>=0));
alter table public.study_ai_usage enable row level security;
revoke all on public.study_ai_usage from public,anon,authenticated;
create function public.reserve_study_ai(p_units integer)
returns boolean language plpgsql security definer set search_path='' as $$
declare d text:='day:'||to_char(now() at time zone 'UTC','YYYY-MM-DD');
 m text:='month:'||to_char(now() at time zone 'UTC','YYYY-MM');
 du integer; mu integer;
begin
 if p_units is null or p_units not in (1,5) then return false; end if;
 perform pg_advisory_xact_lock(730912);
 select units into du from public.study_ai_usage where bucket=d;
 select units into mu from public.study_ai_usage where bucket=m;
 if coalesce(du,0)+p_units>30 or coalesce(mu,0)+p_units>200 then return false; end if;
 insert into public.study_ai_usage values(d,p_units),(m,p_units)
 on conflict(bucket) do update set units=public.study_ai_usage.units+excluded.units;
 delete from public.study_ai_usage where bucket not in (d,m);
 return true;
end; $$;
revoke all on function public.reserve_study_ai(integer) from public,anon,authenticated;
grant execute on function public.reserve_study_ai(integer) to service_role;
commit;