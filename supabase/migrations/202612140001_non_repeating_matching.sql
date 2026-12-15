-- ============================================================================
-- NON-REPEATING DAILY MATCHING + PERSISTENT USER APP SETTINGS
-- ============================================================================

create table if not exists public.user_settings (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  min_age integer not null default 18 check (min_age >= 18 and min_age <= 99),
  max_age integer not null default 60 check (max_age >= 18 and max_age <= 99),
  max_distance_km integer not null default 50 check (max_distance_km >= 1 and max_distance_km <= 500),
  strict_orientation boolean not null default true,
  sound_enabled boolean not null default true,
  haptics_enabled boolean not null default true,
  reckoning_reminders boolean not null default true,
  updated_at timestamptz not null default now()
);

alter table public.user_settings enable row level security;

drop policy if exists "user_settings_select_own" on public.user_settings;
create policy "user_settings_select_own" on public.user_settings
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "user_settings_upsert_own" on public.user_settings;
create policy "user_settings_upsert_own" on public.user_settings
  for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "user_settings_update_own" on public.user_settings;
create policy "user_settings_update_own" on public.user_settings
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create or replace function public.haversine_km(
  lat1 double precision,
  lng1 double precision,
  lat2 double precision,
  lng2 double precision
) returns double precision
language sql
immutable
as $$
  select 6371.0 * 2.0 * asin(
    sqrt(
      least(
        1.0,
        power(sin(radians(lat2 - lat1) / 2.0), 2) +
        cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lng2 - lng1) / 2.0), 2)
      )
    )
  );
$$;

create or replace function public.generate_daily_picks(p_day_number integer)
returns setof public.daily_picks
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_me public.profiles%rowtype;
  v_settings public.user_settings%rowtype;
  v_is_wildcard_day boolean := (mod(p_day_number, 7) = 1);
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if exists (
    select 1 from public.daily_picks
    where user_id = v_uid and pick_date = p_day_number
  ) then
    return query
      select * from public.daily_picks
      where user_id = v_uid and pick_date = p_day_number
      order by order_index asc;
    return;
  end if;

  select * into v_me from public.profiles where id = v_uid;
  if not found then
    return;
  end if;

  select * into v_settings from public.user_settings where user_id = v_uid;
  if not found then
    v_settings.min_age := 18;
    v_settings.max_age := 99;
    v_settings.max_distance_km := 100;
    v_settings.strict_orientation := true;
  end if;

  with candidate_history as (
    select
      p.*,
      (
        select max(prev.pick_date)
        from public.daily_picks prev
        where prev.user_id = v_uid
          and prev.suggested_user_id = p.id
          and prev.pick_date < p_day_number
      ) as last_seen_day,
      public.haversine_km(v_me.lat, v_me.lng, p.lat, p.lng) as distance_km,
      public.is_oriented_compatible(v_me.gender, v_me.sexuality, p.gender, p.sexuality) as is_orient_match
    from public.profiles p
    where p.id <> v_uid
      -- Never show blocked users
      and not exists (
        select 1 from public.user_blocks b
        where (b.blocker_id = v_uid and b.blocked_id = p.id)
           or (b.blocker_id = p.id and b.blocked_id = v_uid)
      )
      -- Never show already-matched users
      and not exists (
        select 1 from public.matches m
        where (m.user1_id = v_uid and m.user2_id = p.id)
           or (m.user1_id = p.id and m.user2_id = v_uid)
      )
  ),
  ranked as (
    select
      c.id as cand_id,
      -- Strictly prefer never-seen profiles first; if pool is exhausted, least-recently-seen
      case when c.last_seen_day is null then 1 else 0 end as is_unseen,
      coalesce(c.last_seen_day, -1) as last_seen_order,
      (
        case when exists (
          select 1 from public.wallets w
          where w.user_id = c.id
            and coalesce((w.super_floated_on_day ->> p_day_number::text)::boolean, false) = true
            and (w.super_float_targets_on_day -> p_day_number::text) ? v_uid::text
        ) then 5000 else 0 end
        + case when c.is_orient_match then 1000 else 0 end
        + case when c.age between v_settings.min_age and v_settings.max_age then 300 else 0 end
        + case when c.distance_km <= v_settings.max_distance_km then 150 else 0 end
        + (
            (case when c.icebreaker_1 in (v_me.icebreaker_1, v_me.icebreaker_2, v_me.icebreaker_3) then 10 else 0 end) +
            (case when c.icebreaker_2 in (v_me.icebreaker_1, v_me.icebreaker_2, v_me.icebreaker_3) then 10 else 0 end) +
            (case when c.icebreaker_3 in (v_me.icebreaker_1, v_me.icebreaker_2, v_me.icebreaker_3) then 10 else 0 end)
          )
      ) as score,
      exists (
        select 1 from public.wallets w
        where w.user_id = c.id
          and coalesce((w.super_floated_on_day ->> p_day_number::text)::boolean, false) = true
          and (w.super_float_targets_on_day -> p_day_number::text) ? v_uid::text
      ) as is_sf
    from candidate_history c
    where (not v_settings.strict_orientation or c.is_orient_match or c.last_seen_day is null)
    order by is_unseen desc, last_seen_order asc, score desc, c.created_at asc
    limit 10
  ),
  indexed as (
    select
      cand_id,
      is_sf,
      (row_number() over (order by is_unseen desc, last_seen_order asc, score desc)) - 1 as idx
    from ranked
  )
  insert into public.daily_picks (
    user_id, suggested_user_id, pick_date, order_index, is_wildcard, is_super_float
  )
  select
    v_uid,
    cand_id,
    p_day_number,
    idx,
    (v_is_wildcard_day and idx = 9),
    is_sf
  from indexed
  on conflict (user_id, suggested_user_id, pick_date) do nothing;

  return query
    select * from public.daily_picks
    where user_id = v_uid and pick_date = p_day_number
    order by order_index asc;
end;
$$;
