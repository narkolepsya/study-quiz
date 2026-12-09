-- Ejecutar después de la migración principal y de habilitar la extensión pg_cron.
select cron.schedule('study-quiz-room-cleanup','15 4 * * *',$$select public.cleanup_study_rooms();$$);