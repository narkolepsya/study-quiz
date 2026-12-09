# Preparación del lanzamiento

La biblioteca inicia vacía y no descarga Arquitectura. El banco original permanece en tests/fixtures/architecture.json para pruebas e importación voluntaria. Los bancos importados, perfiles y progreso existentes se conservan; los datos locales pueden exportarse antes de resetear desde Mis datos.

## Limpieza de Supabase
No se ha borrado ningún dato remoto. Antes de limpiar, exportar bancos que se deseen conservar. En SQL Editor, revisar:
```sql
select id,name,status,created_at,last_activity_at from public.rooms order by created_at;
select count(*) from public.saved_room_quizzes;
select count(*) from auth.users where is_anonymous;
```
Eliminar únicamente salas de prueba identificadas por UUID, después de revisar sus nombres y fechas. La eliminación de una sala elimina respuestas y membresías por cascada. Los bancos guardados son independientes. Eliminar usuarios anónimos de prueba solo si no poseen bancos guardados ni participan en salas que se conservarán; no eliminar usuarios nuevos ni cuotas de IA. La rutina existente cleanup_study_rooms() elimina solo salas caducadas (48 h inactivas o finalizadas hace 7 días).

## Validación
Pruebas offline de Chromium: biblioteca vacía, importación/edición, foco, restauración de barra, accesibilidad de ajustes rápidos y pruebas previas. No constituyen certificación AAA ni validan la sincronización real de varios clientes.
