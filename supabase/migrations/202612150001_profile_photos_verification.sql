alter table public.profiles
  add column if not exists photo_urls jsonb not null default '[]'::jsonb,
  add column if not exists verification_status text not null default 'unverified',
  add column if not exists verification_photo_url text;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'profiles_verification_status_check'
  ) then
    alter table public.profiles
      add constraint profiles_verification_status_check
      check (verification_status in ('unverified', 'pending', 'verified'));
  end if;
end $$;

notify pgrst, 'reload schema';
