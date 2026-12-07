import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const EXPECTED_AMOUNTS_CENTS: Record<string, number> = {
  float_plus_monthly: 17900,
  float_plus_quarterly: 44900,
  bubbles_5: 5500,
  bubbles_15: 12900,
  last_look: 1900,
};

function timingSafeEqualHex(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

async function computeHmacSha512Hex(secret: string, rawBody: string): Promise<string> {
  const enc = new TextEncoder();
  const key = await crypto.subtle.importKey(
    'raw',
    enc.encode(secret),
    { name: 'HMAC', hash: 'SHA-512' },
    false,
    ['sign']
  );
  const sigBuffer = await crypto.subtle.sign('HMAC', key, enc.encode(rawBody));
  return Array.from(new Uint8Array(sigBuffer))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

Deno.serve(async (req) => {
  const paystackSecret = Deno.env.get('PAYSTACK_SECRET_KEY');
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

  if (!paystackSecret) {
    return new Response('PAYSTACK_SECRET_KEY not configured', { status: 500 });
  }

  const signature = req.headers.get('x-paystack-signature');
  if (!signature) {
    return new Response('Missing x-paystack-signature', { status: 400 });
  }

  const rawBody = await req.text();
  const expectedSig = await computeHmacSha512Hex(paystackSecret, rawBody);
  if (!timingSafeEqualHex(expectedSig.toLowerCase(), signature.toLowerCase())) {
    return new Response('Invalid Paystack signature', { status: 401 });
  }

  const event = JSON.parse(rawBody) as {
    event?: string;
    data?: {
      reference?: string;
      amount?: number;
      currency?: string;
      customer?: { customer_code?: string };
      metadata?: {
        userId?: string;
        productKey?: string;
        matchId?: string;
        icebreakerText?: string;
      };
    };
  };

  if (event.event !== 'charge.success' || !event.data) {
    return new Response(JSON.stringify({ received: true }), {
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const tx = event.data;
  const reference = tx.reference;
  const userId = tx.metadata?.userId;
  const productKey = tx.metadata?.productKey;
  const amount = Number(tx.amount ?? 0);
  const currency = (tx.currency || '').toUpperCase();

  if (!reference || !userId || !productKey || currency !== 'ZAR') {
    return new Response(JSON.stringify({ ignored: true }), {
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const minExpected = EXPECTED_AMOUNTS_CENTS[productKey];
  if (!minExpected || amount < minExpected) {
    return new Response('Amount mismatch', { status: 400 });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey);

  // Idempotency guard: ignore duplicate webhook deliveries for the same reference
  const { error: txErr } = await admin.from('payment_transactions').insert({
    reference,
    user_id: userId,
    product_key: productKey,
    amount_cents: amount,
    currency,
    status: 'completed',
  });

  if (txErr) {
    // Primary key conflict means this reference was already fulfilled
    return new Response(JSON.stringify({ received: true, duplicate: true }), {
      headers: { 'Content-Type': 'application/json' },
    });
  }

  if (productKey === 'float_plus_monthly' || productKey === 'float_plus_quarterly') {
    const days = productKey === 'float_plus_quarterly' ? 90 : 30;
    const expiresAt = new Date(Date.now() + days * 24 * 3600 * 1000).toISOString();
    await admin.from('subscriptions').upsert(
      {
        user_id: userId,
        tier: productKey,
        stripe_customer_id: tx.customer?.customer_code || null,
        stripe_subscription_id: reference,
        expires_at: expiresAt,
      },
      { onConflict: 'user_id' }
    );
  } else if (productKey === 'bubbles_5' || productKey === 'bubbles_15') {
    const packSize = productKey === 'bubbles_15' ? 15 : 5;
    await admin.rpc('credit_user_bubbles', {
      p_user_id: userId,
      p_amount: packSize,
    });
  } else if (productKey === 'last_look') {
    const matchId = tx.metadata?.matchId;
    const icebreakerText = tx.metadata?.icebreakerText;
    if (matchId && icebreakerText) {
      const { data: wallet } = await admin
        .from('wallets')
        .select('last_look_match_ids')
        .eq('user_id', userId)
        .single();
      const currentIds: string[] = wallet?.last_look_match_ids || [];
      if (!currentIds.includes(matchId)) {
        await admin
          .from('wallets')
          .update({ last_look_match_ids: [...currentIds, matchId] })
          .eq('user_id', userId);
      }
      await admin.from('messages').insert({
        match_id: matchId,
        sender_id: userId,
        content: `✨ [LAST LOOK ICEBREAKER]: ${icebreakerText}`,
      });
    }
  }

  return new Response(JSON.stringify({ received: true, fulfilled: productKey }), {
    headers: { 'Content-Type': 'application/json' },
  });
});
