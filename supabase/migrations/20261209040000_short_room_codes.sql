begin;
-- Preserve existing invitation codes. New codes contain 12 random hex characters.
alter table public.rooms alter column code set default upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12));
commit;