-- Local disposable PostgreSQL fixture. Not a production migration.
create role anon nologin;
create role authenticated nologin;
create role service_role nologin;
create schema auth;
create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
grant usage on schema auth to authenticated,anon;
create table public.rooms(id uuid primary key default gen_random_uuid(),code text unique default upper(substr(replace(gen_random_uuid()::text,'-',''),1,12)),host_id uuid not null references auth.users on delete cascade,name text not null check(char_length(name) between 1 and 100),quiz jsonb not null,mode text not null default 'collaborative' check(mode in ('collaborative','competitive')),status text not null default 'waiting' check(status in ('waiting','active','finished')),current_question integer not null default 0 check(current_question>=0),created_at timestamptz not null default now());
create table public.room_members(room_id uuid references public.rooms on delete cascade,user_id uuid references auth.users on delete cascade,display_name text not null check(char_length(display_name) between 1 and 50),color text not null default '#C6B9EF' check(color ~ '^#[0-9A-Fa-f]{6}$'),joined_at timestamptz not null default now(),primary key(room_id,user_id));
create table public.room_answers(room_id uuid,user_id uuid,question_id text,answer jsonb not null,justification text check(char_length(justification)<=8000),submitted_at timestamptz not null default now(),primary key(room_id,user_id,question_id),foreign key(room_id,user_id) references public.room_members on delete cascade);
alter table public.rooms enable row level security;
alter table public.room_members enable row level security;
alter table public.room_answers enable row level security;
grant select on public.rooms,public.room_members,public.room_answers to authenticated;
create function public.is_room_member(target_room uuid) returns boolean language sql stable security definer set search_path='' as $$select exists(select 1 from public.room_members where room_id=target_room and user_id=auth.uid())$$;
revoke all on function public.is_room_member(uuid) from public,anon;
grant execute on function public.is_room_member(uuid) to authenticated;
create policy "Members read rooms" on public.rooms for select to authenticated using(public.is_room_member(id));
create policy "Members read members" on public.room_members for select to authenticated using(public.is_room_member(room_id));
create policy "Own answers" on public.room_answers for select to authenticated using(user_id=auth.uid() and public.is_room_member(room_id));
-- Minimal initial RPC contract reconstructed for the fixture; production RPCs are not replaced.
create function public.create_study_room(p_name text,p_quiz jsonb,p_display_name text,p_color text default '#C6B9EF') returns uuid language plpgsql security definer set search_path='' as $$
declare rid uuid;
begin
 if auth.uid() is null or jsonb_typeof(p_quiz) is distinct from 'array' then raise exception 'Invalid room';end if;
 if jsonb_array_length(p_quiz) not between 1 and 200 or octet_length(p_quiz::text)>1048576 then raise exception 'Invalid quiz';end if;
 insert into public.rooms(host_id,name,quiz) values(auth.uid(),p_name,p_quiz) returning id into rid;
 insert into public.room_members(room_id,user_id,display_name,color) values(rid,auth.uid(),p_display_name,p_color);
 return rid;
end;$$;
create function public.join_study_room(p_code text,p_display_name text,p_color text default '#C6B9EF') returns uuid language plpgsql security definer set search_path='' as $$
declare rid uuid;
begin
 if auth.uid() is null then raise exception 'Not authorized';end if;
 select id into rid from public.rooms where code=p_code and status='waiting' for update;
 if not found then raise exception 'Room unavailable';end if;
 insert into public.room_members(room_id,user_id,display_name,color) values(rid,auth.uid(),p_display_name,p_color) on conflict do nothing;
 return rid;
end;$$;
revoke all on function public.create_study_room(text,jsonb,text,text),public.join_study_room(text,text,text) from public,anon;
grant execute on function public.create_study_room(text,jsonb,text,text),public.join_study_room(text,text,text) to authenticated;
create publication supabase_realtime;
insert into auth.users values('00000000-0000-4000-8000-000000000001'),('00000000-0000-4000-8000-000000000002'),('00000000-0000-4000-8000-000000000003');
