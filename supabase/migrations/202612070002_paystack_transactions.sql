-- Track processed Paystack payment references for idempotent webhook fulfillment
create table if not exists public.payment_transactions (
  reference text primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  product_key text not null,
  amount_cents integer not null,
  currency text not null default 'ZAR',
  status text not null default 'completed',
  created_at timestamptz not null default now()
);

alter table public.payment_transactions enable row level security;

drop policy if exists "payment_transactions_select_own" on public.payment_transactions;
create policy "payment_transactions_select_own" on public.payment_transactions
  for select to authenticated
  using (auth.uid() = user_id);
