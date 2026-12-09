begin;
alter table public.room_members add column if not exists avatar_photo text not null default '';
alter table public.room_members add constraint room_avatar_valid check (length(avatar_photo)<=36000 and (avatar_photo='' or avatar_photo ~ '^data:image/jpeg;base64,[A-Za-z0-9+/]+={0,2}$'));
create or replace function public.set_room_avatar(p_room uuid,p_photo text)
returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not public.is_room_member(p_room) then raise exception 'Not authorized'; end if;
 update public.room_members set avatar_photo=coalesce(p_photo,'') where room_id=p_room and user_id=auth.uid();
end; $$;
revoke all on function public.set_room_avatar(uuid,text) from public,anon;
grant execute on function public.set_room_avatar(uuid,text) to authenticated;
create or replace function public.replace_room_quiz(p_room uuid,p_quiz jsonb)
returns void language plpgsql security definer set search_path='' as $$
declare r public.rooms%rowtype;
begin
 select * into r from public.rooms where id=p_room for update;
 if not found or auth.uid() is null or r.host_id<>auth.uid() or r.status<>'waiting' then raise exception 'Solo el anfitrión puede cambiar el cuestionario antes de empezar.'; end if;
 if jsonb_typeof(p_quiz) is distinct from 'array' then raise exception 'Banco inválido'; end if;
 if jsonb_array_length(p_quiz) not between 1 and 200 or octet_length(p_quiz::text)>1048576 then raise exception 'Banco demasiado grande o vacío'; end if;
 if exists(select 1 from jsonb_array_elements(p_quiz) q where jsonb_typeof(q) is distinct from 'object' or coalesce(q->>'id','')='' or coalesce(q->>'prompt','')='') or (select count(distinct q->>'id') from jsonb_array_elements(p_quiz) q)<>jsonb_array_length(p_quiz) then raise exception 'Preguntas inválidas'; end if;
 update public.rooms set quiz=p_quiz where id=p_room;
end; $$;
revoke all on function public.replace_room_quiz(uuid,jsonb) from public,anon;
grant execute on function public.replace_room_quiz(uuid,jsonb) to authenticated;
commit;