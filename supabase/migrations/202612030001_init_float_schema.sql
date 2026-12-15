-- ============================================================================
-- FLOAT PRODUCTION SCHEMA, RLS POLICIES, REALTIME, STORAGE & ATOMIC RPCS
-- ============================================================================
--version: Hlamalani@Vi

create extension if not exists "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. TABLES
-- ----------------------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(trim(display_name)) >= 2),
  age integer not null check (age >= 18 and age <= 99),
  gender text not null,
  sexuality text not null,
  city text not null,
  lat double precision not null default 40.7128,
  lng double precision not null default -74.0060,
  bio text not null check (char_length(trim(bio)) >= 150),
  icebreaker_1 text not null,
  icebreaker_2 text not null,
  icebreaker_3 text not null,
  avatar_url text not null,
  photo_urls jsonb not null default '[]'::jsonb,
  verification_status text not null default 'unverified'
    check (verification_status in ('unverified', 'pending', 'verified')),
  verification_photo_url text,
  popped_count integer not null default 0 check (popped_count >= 0),
  is_ghost boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.wallets (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  bubbles integer not null default 3 check (bubbles >= 0),
  rewinds_used_on_day jsonb not null default '{}'::jsonb,
  super_floated_on_day jsonb not null default '{}'::jsonb,
  super_float_targets_on_day jsonb not null default '{}'::jsonb,
  wildcard_pass_on_day jsonb not null default '{}'::jsonb,
  pop_shield_expires_at timestamptz,
  ghost_expires_at timestamptz,
  last_look_match_ids uuid[] not null default '{}',
  updated_at timestamptz not null default now()
);

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  tier text not null check (tier in ('float_plus_monthly', 'float_plus_quarterly')),
  stripe_customer_id text,
  stripe_subscription_id text,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

create table if not exists public.daily_picks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  suggested_user_id uuid not null references public.profiles(id) on delete cascade,
  pick_date integer not null,
  order_index integer not null default 0,
  is_popped boolean not null default false,
  is_saved boolean not null default false,
  is_wildcard boolean not null default false,
  is_super_float boolean not null default false,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  unique (user_id, suggested_user_id, pick_date)
);

create table if not exists public.reckoning_queue (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  suitor_id uuid not null references public.profiles(id) on delete cascade,
  day_number integer not null,
  is_mutual_float boolean not null default false,
  is_fate_match boolean not null default false,
  notification_text text not null,
  expires_at timestamptz not null default (now() + interval '24 hours'),
  status text not null default 'pending' check (status in ('pending', 'accepted', 'popped')),
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  unique (user_id, suitor_id, day_number)
);

create table if not exists public.matches (
  id uuid primary key default gen_random_uuid(),
  user1_id uuid not null references public.profiles(id) on delete cascade,
  user2_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  chat_expires_at timestamptz not null default (now() + interval '72 hours'),
  is_fate_match boolean not null default false,
  is_locked boolean not null default false,
  compatibility_status text not null default 'pending_ai_test' check (compatibility_status in ('pending_ai_test', 'passed', 'failed')),
  ai_questions jsonb not null default '[]'::jsonb,
  answers_by_user jsonb not null default '{}'::jsonb,
  compatibility_score integer,
  check (user1_id <> user2_id)
);

create unique index if not exists matches_unique_pair_idx
  on public.matches (least(user1_id, user2_id), greatest(user1_id, user2_id));

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null references public.matches(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  content text not null check (char_length(trim(content)) > 0 and char_length(content) <= 2000),
  created_at timestamptz not null default now()
);

create table if not exists public.pop_log (
  id uuid primary key default gen_random_uuid(),
  popper_id uuid not null references public.profiles(id) on delete cascade,
  popped_id uuid not null references public.profiles(id) on delete cascade,
  shielded boolean not null default false,
  popped_at timestamptz not null default now()
);

create table if not exists public.user_blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id)
);

create table if not exists public.user_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reported_id uuid not null references public.profiles(id) on delete cascade,
  reason text not null,
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- 2. PROTECTION TRIGGERS (PREVENT CLIENT SPOOFING OF POPPED_COUNT)
-- ----------------------------------------------------------------------------

create or replace function public.protect_profile_server_fields()
returns trigger
language plpgsql
as $$
begin
  if auth.role() = 'authenticated' then
    if tg_op = 'INSERT' then
      new.popped_count := 0;
      new.is_ghost := false;
    elsif tg_op = 'UPDATE' then
      new.popped_count := old.popped_count;
      new.is_ghost := old.is_ghost;
    end if;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_protect_profile_server_fields on public.profiles;
create trigger trg_protect_profile_server_fields
  before insert or update on public.profiles
  for each row execute function public.protect_profile_server_fields();

create or replace function public.ensure_wallet_for_profile()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.wallets (user_id)
  values (new.id)
  on conflict (user_id) do nothing;
  return new;
end;
$$;

drop trigger if exists trg_ensure_wallet_for_profile on public.profiles;
create trigger trg_ensure_wallet_for_profile
  after insert on public.profiles
  for each row execute function public.ensure_wallet_for_profile();

-- ----------------------------------------------------------------------------
-- 3. ROW LEVEL SECURITY (RLS)
-- ----------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.wallets enable row level security;
alter table public.subscriptions enable row level security;
alter table public.daily_picks enable row level security;
alter table public.reckoning_queue enable row level security;
alter table public.matches enable row level security;
alter table public.messages enable row level security;
alter table public.pop_log enable row level security;
alter table public.user_blocks enable row level security;
alter table public.user_reports enable row level security;

-- Profiles: authenticated users can browse profiles (excluding blocked pairs); only owner inserts/updates
drop policy if exists "profiles_select_auth" on public.profiles;
create policy "profiles_select_auth" on public.profiles
  for select to authenticated
  using (
    not exists (
      select 1 from public.user_blocks b
      where (b.blocker_id = auth.uid() and b.blocked_id = profiles.id)
         or (b.blocker_id = profiles.id and b.blocked_id = auth.uid())
    )
  );

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert to authenticated
  with check (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- Wallets & Subscriptions: read-only to owner (mutated exclusively via RPCs or Stripe webhook)
drop policy if exists "wallets_select_own" on public.wallets;
create policy "wallets_select_own" on public.wallets
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "subscriptions_select_own" on public.subscriptions;
create policy "subscriptions_select_own" on public.subscriptions
  for select to authenticated
  using (auth.uid() = user_id);

-- Daily Picks & Reckoning Queue: read-only to owner (mutated via RPCs)
drop policy if exists "daily_picks_select_own" on public.daily_picks;
create policy "daily_picks_select_own" on public.daily_picks
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "reckoning_select_own" on public.reckoning_queue;
create policy "reckoning_select_own" on public.reckoning_queue
  for select to authenticated
  using (auth.uid() = user_id);

-- Matches: visible only to match participants
drop policy if exists "matches_select_participant" on public.matches;
create policy "matches_select_participant" on public.matches
  for select to authenticated
  using (auth.uid() = user1_id or auth.uid() = user2_id);

-- Messages: visible to match participants; insertable only when chat passed & active
drop policy if exists "messages_select_participant" on public.messages;
create policy "messages_select_participant" on public.messages
  for select to authenticated
  using (
    exists (
      select 1 from public.matches m
      where m.id = messages.match_id
        and (m.user1_id = auth.uid() or m.user2_id = auth.uid())
    )
  );

drop policy if exists "messages_insert_active_match" on public.messages;
create policy "messages_insert_active_match" on public.messages
  for insert to authenticated
  with check (
    auth.uid() = sender_id
    and exists (
      select 1 from public.matches m
      where m.id = messages.match_id
        and (m.user1_id = auth.uid() or m.user2_id = auth.uid())
        and m.compatibility_status = 'passed'
        and m.is_locked = false
        and m.chat_expires_at > now()
    )
  );

-- Pop Log: strictly FLOAT+ subscribers viewing who popped them
drop policy if exists "pop_log_select_float_plus" on public.pop_log;
create policy "pop_log_select_float_plus" on public.pop_log
  for select to authenticated
  using (
    auth.uid() = popped_id
    and exists (
      select 1 from public.subscriptions s
      where s.user_id = auth.uid()
        and s.expires_at > now()
    )
  );

-- Blocks & Reports
drop policy if exists "blocks_manage_own" on public.user_blocks;
create policy "blocks_manage_own" on public.user_blocks
  for all to authenticated
  using (auth.uid() = blocker_id)
  with check (auth.uid() = blocker_id);

drop policy if exists "reports_insert_own" on public.user_reports;
create policy "reports_insert_own" on public.user_reports
  for insert to authenticated
  with check (auth.uid() = reporter_id);

-- ----------------------------------------------------------------------------
-- 4. STORAGE BUCKET FOR PROFILE AVATARS
-- ----------------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do nothing;

drop policy if exists "avatars_public_read" on storage.objects;
create policy "avatars_public_read" on storage.objects
  for select to public
  using (bucket_id = 'avatars');

drop policy if exists "avatars_user_upload" on storage.objects;
create policy "avatars_user_upload" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "avatars_user_update" on storage.objects;
create policy "avatars_user_update" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

-- ----------------------------------------------------------------------------
-- 5. REALTIME PUBLICATION
-- ----------------------------------------------------------------------------

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'matches'
  ) then
    alter publication supabase_realtime add table public.matches;
  end if;
end $$;

-- ----------------------------------------------------------------------------
-- 6. ATOMIC SERVER-SIDE RPCS
-- ----------------------------------------------------------------------------

create or replace function public.is_oriented_compatible(
  g1 text, s1 text, g2 text, s2 text
) returns boolean
language sql
immutable
as $$
  select (
    case
      when s1 in ('Bisexual', 'Queer') then true
      when s1 = 'Straight' then (g1 = 'Woman' and g2 = 'Man') or (g1 = 'Man' and g2 = 'Woman') or (g1 not in ('Woman', 'Man'))
      when s1 = 'Gay' then g1 = g2
      when s1 = 'Lesbian' then g2 = 'Woman'
      else true
    end
  ) and (
    case
      when s2 in ('Bisexual', 'Queer') then true
      when s2 = 'Straight' then (g2 = 'Woman' and g1 = 'Man') or (g2 = 'Man' and g1 = 'Woman') or (g2 not in ('Woman', 'Man'))
      when s2 = 'Gay' then g2 = g1
      when s2 = 'Lesbian' then g1 = 'Woman'
      else true
    end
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

  with ranked as (
    select
      p.id as cand_id,
      (
        case when exists (
          select 1 from public.wallets w
          where w.user_id = p.id
            and coalesce((w.super_floated_on_day ->> p_day_number::text)::boolean, false) = true
            and (w.super_float_targets_on_day -> p_day_number::text) ? v_uid::text
        ) then 5000 else 0 end
        + case when public.is_oriented_compatible(v_me.gender, v_me.sexuality, p.gender, p.sexuality) then 1000 else 0 end
        + (
            (case when p.icebreaker_1 in (v_me.icebreaker_1, v_me.icebreaker_2, v_me.icebreaker_3) then 10 else 0 end) +
            (case when p.icebreaker_2 in (v_me.icebreaker_1, v_me.icebreaker_2, v_me.icebreaker_3) then 10 else 0 end) +
            (case when p.icebreaker_3 in (v_me.icebreaker_1, v_me.icebreaker_2, v_me.icebreaker_3) then 10 else 0 end)
          )
      ) as score,
      exists (
        select 1 from public.wallets w
        where w.user_id = p.id
          and coalesce((w.super_floated_on_day ->> p_day_number::text)::boolean, false) = true
          and (w.super_float_targets_on_day -> p_day_number::text) ? v_uid::text
      ) as is_sf
    from public.profiles p
    where p.id <> v_uid
      and not exists (
        select 1 from public.user_blocks b
        where (b.blocker_id = v_uid and b.blocked_id = p.id)
           or (b.blocker_id = p.id and b.blocked_id = v_uid)
      )
    order by score desc, p.created_at asc
    limit 10
  ),
  indexed as (
    select
      cand_id,
      is_sf,
      (row_number() over (order by score desc)) - 1 as idx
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

create or replace function public.decide_daily_pick(p_pick_id uuid, p_decision text)
returns public.daily_picks
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_pick public.daily_picks%rowtype;
  v_shielded boolean := false;
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;
  if p_decision not in ('pop', 'float') then raise exception 'Invalid decision'; end if;

  select * into v_pick from public.daily_picks where id = p_pick_id and user_id = v_uid for update;
  if not found then raise exception 'Pick not found'; end if;

  update public.daily_picks
  set
    is_popped = (p_decision = 'pop'),
    is_saved = (p_decision = 'float'),
    decided_at = now()
  where id = p_pick_id
  returning * into v_pick;

  if p_decision = 'pop' then
    select coalesce(w.pop_shield_expires_at > now(), false)
      into v_shielded
      from public.wallets w
      where w.user_id = v_pick.suggested_user_id;

    if not coalesce(v_shielded, false) then
      update public.profiles
      set popped_count = popped_count + 1
      where id = v_pick.suggested_user_id;
    end if;

    insert into public.pop_log (popper_id, popped_id, shielded)
    values (v_uid, v_pick.suggested_user_id, coalesce(v_shielded, false));
  end if;

  return v_pick;
end;
$$;

create or replace function public.run_reckoning_for_user(p_day_number integer)
returns setof public.reckoning_queue
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;

  -- Real admirers who floated the user today
  insert into public.reckoning_queue (
    user_id, suitor_id, day_number, is_mutual_float, is_fate_match, notification_text
  )
  select
    v_uid,
    dp.user_id,
    p_day_number,
    exists (
      select 1 from public.daily_picks mine
      where mine.user_id = v_uid
        and mine.suggested_user_id = dp.user_id
        and mine.pick_date = p_day_number
        and mine.is_saved = true
    ) as is_mutual,
    exists (
      select 1 from public.daily_picks mine
      where mine.user_id = v_uid
        and mine.suggested_user_id = dp.user_id
        and mine.pick_date = p_day_number
        and mine.is_saved = true
        and mine.is_wildcard = true
    ) as is_fate,
    coalesce(p.display_name, 'Someone') || ' didn''t pop and wants to connect with you...'
  from public.daily_picks dp
  join public.profiles p on p.id = dp.user_id
  where dp.suggested_user_id = v_uid
    and dp.pick_date = p_day_number
    and dp.is_saved = true
    and not exists (
      select 1 from public.user_blocks b
      where (b.blocker_id = v_uid and b.blocked_id = dp.user_id)
         or (b.blocker_id = dp.user_id and b.blocked_id = v_uid)
    )
  on conflict (user_id, suitor_id, day_number) do nothing;

  return query
    select * from public.reckoning_queue
    where user_id = v_uid
    order by created_at desc;
end;
$$;

create or replace function public.resolve_reckoning_item(p_item_id uuid, p_decision text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_item public.reckoning_queue%rowtype;
  v_match public.matches%rowtype;
  v_shielded boolean := false;
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;
  if p_decision not in ('accept', 'pop') then raise exception 'Invalid decision'; end if;

  select * into v_item from public.reckoning_queue where id = p_item_id and user_id = v_uid for update;
  if not found then raise exception 'Reckoning item not found'; end if;

  update public.reckoning_queue
  set status = case when p_decision = 'accept' then 'accepted' else 'popped' end,
      resolved_at = now()
  where id = p_item_id
  returning * into v_item;

  if p_decision = 'pop' then
    select coalesce(w.pop_shield_expires_at > now(), false)
      into v_shielded
      from public.wallets w
      where w.user_id = v_item.suitor_id;

    if not coalesce(v_shielded, false) then
      update public.profiles
      set popped_count = popped_count + 1
      where id = v_item.suitor_id;
    end if;

    insert into public.pop_log (popper_id, popped_id, shielded)
    values (v_uid, v_item.suitor_id, coalesce(v_shielded, false));

    return jsonb_build_object('item', to_jsonb(v_item), 'match', null);
  end if;

  select * into v_match
  from public.matches
  where (user1_id = v_uid and user2_id = v_item.suitor_id)
     or (user1_id = v_item.suitor_id and user2_id = v_uid)
  limit 1;

  if not found then
    insert into public.matches (user1_id, user2_id, is_fate_match)
    values (v_uid, v_item.suitor_id, v_item.is_fate_match)
    returning * into v_match;
  end if;

  return jsonb_build_object('item', to_jsonb(v_item), 'match', to_jsonb(v_match));
end;
$$;

create or replace function public.submit_compatibility_answers(p_match_id uuid, p_answers integer[])
returns public.matches
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_match public.matches%rowtype;
  v_answers jsonb;
  v_partner_id uuid;
  v_a1 jsonb;
  v_a2 jsonb;
  v_score integer := 0;
  v_status text := 'pending_ai_test';
  i integer;
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;
  if array_length(p_answers, 1) <> 3 then raise exception 'Exactly 3 answers required'; end if;

  select * into v_match
  from public.matches
  where id = p_match_id and (user1_id = v_uid or user2_id = v_uid)
  for update;
  if not found then raise exception 'Match not found'; end if;

  v_partner_id := case when v_match.user1_id = v_uid then v_match.user2_id else v_match.user1_id end;
  v_answers := coalesce(v_match.answers_by_user, '{}'::jsonb) || jsonb_build_object(v_uid::text, to_jsonb(p_answers));

  v_a1 := v_answers -> v_match.user1_id::text;
  v_a2 := v_answers -> v_match.user2_id::text;

  if v_a1 is not null and v_a2 is not null then
    for i in 0..2 loop
      if (v_a1 ->> i)::integer = (v_a2 ->> i)::integer then
        v_score := v_score + 1;
      end if;
    end loop;

    if v_score >= 2 then
      v_status := 'passed';
      insert into public.messages (match_id, sender_id, content)
      values (
        v_match.id,
        v_partner_id,
        '🎉 We scored ' || v_score || '/3 on the AI Compatibility Check! Chat is now open for 72 hours.'
      );
    else
      v_status := 'failed';
    end if;
  end if;

  update public.matches
  set
    answers_by_user = v_answers,
    compatibility_status = v_status,
    compatibility_score = case when v_status = 'pending_ai_test' then null else v_score end,
    chat_expires_at = case when v_status = 'passed' then now() + interval '72 hours' else chat_expires_at end
  where id = p_match_id
  returning * into v_match;

  return v_match;
end;
$$;

create or replace function public.unlock_match_chat(p_match_id uuid, p_quiz_summary text)
returns public.matches
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_match public.matches%rowtype;
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;

  update public.matches
  set is_locked = false,
      chat_expires_at = now() + interval '72 hours'
  where id = p_match_id
    and (user1_id = v_uid or user2_id = v_uid)
    and compatibility_status = 'passed'
  returning * into v_match;

  if not found then raise exception 'Match not found'; end if;

  insert into public.messages (match_id, sender_id, content)
  values (v_match.id, v_uid, '🔓 Unlocked our chat via the 3-Question Compatibility Quiz! (' || p_quiz_summary || ')');

  return v_match;
end;
$$;

create or replace function public.spend_bubbles_for_perk(p_perk_type text, p_day_number integer)
returns public.wallets
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_wallet public.wallets%rowtype;
  v_cost integer;
  v_targets uuid[];
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;

  v_cost := case p_perk_type
    when 'super_float' then 1
    when 'pop_shield' then 2
    when 'wildcard_pass' then 3
    else 0
  end;
  if v_cost = 0 then raise exception 'Unknown perk'; end if;

  select * into v_wallet from public.wallets where user_id = v_uid for update;
  if not found then
    insert into public.wallets (user_id) values (v_uid) returning * into v_wallet;
  end if;

  if v_wallet.bubbles < v_cost then
    raise exception 'Not enough Bubbles';
  end if;

  if p_perk_type = 'super_float' then
    select array_agg(id) into v_targets from (
      select p.id from public.profiles p where p.id <> v_uid order by random() limit 5
    ) t;
    update public.wallets
    set
      bubbles = bubbles - v_cost,
      super_floated_on_day = super_floated_on_day || jsonb_build_object(p_day_number::text, true),
      super_float_targets_on_day = super_float_targets_on_day || jsonb_build_object(p_day_number::text, coalesce(to_jsonb(v_targets), '[]'::jsonb)),
      updated_at = now()
    where user_id = v_uid
    returning * into v_wallet;
  elsif p_perk_type = 'pop_shield' then
    update public.wallets
    set
      bubbles = bubbles - v_cost,
      pop_shield_expires_at = now() + interval '24 hours',
      updated_at = now()
    where user_id = v_uid
    returning * into v_wallet;
  elsif p_perk_type = 'wildcard_pass' then
    update public.wallets
    set
      bubbles = bubbles - v_cost,
      wildcard_pass_on_day = wildcard_pass_on_day || jsonb_build_object(p_day_number::text, true),
      updated_at = now()
    where user_id = v_uid
    returning * into v_wallet;

    insert into public.daily_picks (user_id, suggested_user_id, pick_date, order_index, is_wildcard)
    select v_uid, p.id, p_day_number, 100 + row_number() over (), true
    from public.profiles p
    where p.id <> v_uid
      and not exists (
        select 1 from public.daily_picks dp
        where dp.user_id = v_uid and dp.pick_date = p_day_number and dp.suggested_user_id = p.id
      )
    limit 5
    on conflict (user_id, suggested_user_id, pick_date) do nothing;
  end if;

  return v_wallet;
end;
$$;

create or replace function public.rewind_last_pop(p_day_number integer)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_wallet public.wallets%rowtype;
  v_pick public.daily_picks%rowtype;
  v_has_sub boolean := false;
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;

  select exists (
    select 1 from public.subscriptions where user_id = v_uid and expires_at > now()
  ) into v_has_sub;
  if not v_has_sub then raise exception 'FLOAT+ subscription required'; end if;

  select * into v_wallet from public.wallets where user_id = v_uid for update;
  if coalesce((v_wallet.rewinds_used_on_day ->> p_day_number::text)::boolean, false) then
    raise exception 'Daily Rewind already used today';
  end if;

  select * into v_pick
  from public.daily_picks
  where user_id = v_uid and pick_date = p_day_number and is_popped = true
  order by decided_at desc nulls last
  limit 1
  for update;

  if not found then raise exception 'No popped balloons to rewind today'; end if;

  update public.daily_picks
  set is_popped = false, is_saved = false, decided_at = null
  where id = v_pick.id;

  update public.wallets
  set rewinds_used_on_day = rewinds_used_on_day || jsonb_build_object(p_day_number::text, true),
      updated_at = now()
  where user_id = v_uid;

  return v_pick.id;
end;
$$;

create or replace function public.toggle_ghost_float()
returns public.wallets
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_wallet public.wallets%rowtype;
  v_has_sub boolean := false;
  v_active boolean := false;
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;

  select exists (
    select 1 from public.subscriptions where user_id = v_uid and expires_at > now()
  ) into v_has_sub;
  if not v_has_sub then raise exception 'FLOAT+ subscription required'; end if;

  select * into v_wallet from public.wallets where user_id = v_uid for update;
  v_active := coalesce(v_wallet.ghost_expires_at > now(), false);

  update public.wallets
  set ghost_expires_at = case when v_active then null else now() + interval '7 days' end,
      updated_at = now()
  where user_id = v_uid
  returning * into v_wallet;

  update public.profiles
  set is_ghost = not v_active
  where id = v_uid;

  return v_wallet;
end;
$$;

create or replace function public.report_and_block_user(
  p_target_user_id uuid,
  p_reason text,
  p_block boolean default true
) returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;
  if p_target_user_id = v_uid then raise exception 'Cannot target self'; end if;

  insert into public.user_reports (reporter_id, reported_id, reason)
  values (v_uid, p_target_user_id, coalesce(nullif(trim(p_reason), ''), 'Inappropriate behavior'));

  if p_block then
    insert into public.user_blocks (blocker_id, blocked_id)
    values (v_uid, p_target_user_id)
    on conflict do nothing;
  end if;
end;
$$;
