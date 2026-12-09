-- Ejecutar en SQL Editor solo cuando no haya sesiones de estudio activas.
-- Este archivo NO elimina nada por defecto: insertar únicamente UUID de pruebas confirmados.
begin;
create temporary table launch_test_rooms(id uuid primary key) on commit drop;
create temporary table launch_test_users(id uuid primary key) on commit drop;
-- insert into launch_test_rooms values ('UUID-DE-SALA');
-- insert into launch_test_users values ('UUID-DE-USUARIO');
-- Revisar las filas antes de ejecutar los DELETE en una ejecución confirmada.
select r.id,r.name,r.status,r.created_at from public.rooms r join launch_test_rooms t on t.id=r.id;
select u.id,u.created_at from auth.users u join launch_test_users t on t.id=u.id where u.is_anonymous;
-- Protege salas activas de forma deliberada: usar la interfaz para terminarlas primero.
delete from public.rooms r using launch_test_rooms t where r.id=t.id and r.status<>'active' returning r.id,r.name;
-- Un usuario de prueba solo se borra si no conserva salas, membresías o bancos guardados.
delete from auth.users u using launch_test_users t where u.id=t.id and u.is_anonymous
 and not exists(select 1 from public.rooms r where r.host_id=u.id)
 and not exists(select 1 from public.room_members m where m.user_id=u.id)
 and not exists(select 1 from public.saved_room_quizzes q where q.owner_id=u.id)
 returning u.id;
rollback; -- Ensayo seguro. Cambiar a COMMIT exclusivamente tras verificar la selección.
