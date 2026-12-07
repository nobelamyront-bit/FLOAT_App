-- Atomic Bubble crediting for Stripe webhook fulfillment
create or replace function public.credit_user_bubbles(
  p_user_id uuid,
  p_amount integer
) returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_amount <= 0 then
    raise exception 'Amount must be positive';
  end if;

  insert into public.wallets (user_id, bubbles, updated_at)
  values (p_user_id, 3 + p_amount, now())
  on conflict (user_id) do update
  set bubbles = public.wallets.bubbles + p_amount,
      updated_at = now();
end;
$$;

revoke all on function public.credit_user_bubbles(uuid, integer) from public, anon, authenticated;
grant execute on function public.credit_user_bubbles(uuid, integer) to service_role;
