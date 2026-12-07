import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { corsHeaders } from '../_shared/cors.ts';

type ProductKey =
  | 'float_plus_monthly'
  | 'float_plus_quarterly'
  | 'bubbles_5'
  | 'bubbles_15'
  | 'last_look';

const PRODUCT_CATALOG: Record<
  ProductKey,
  { name: string; amountCents: number; planEnvKey?: string }
> = {
  float_plus_monthly: {
    name: 'FLOAT+ Monthly (30 Days)',
    amountCents: 17900, // R179.00
    planEnvKey: 'PAYSTACK_PLAN_FLOAT_PLUS_MONTHLY',
  },
  float_plus_quarterly: {
    name: 'FLOAT+ Quarterly (90 Days)',
    amountCents: 44900, // R449.00
  },
  bubbles_5: {
    name: 'FLOAT 5 Bubbles Pack',
    amountCents: 5500, // R55.00
  },
  bubbles_15: {
    name: 'FLOAT 15 Bubbles Pack',
    amountCents: 12900, // R129.00
  },
  last_look: {
    name: 'FLOAT Last Look Icebreaker',
    amountCents: 1900, // R19.00
  },
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
    const paystackKey = Deno.env.get('PAYSTACK_SECRET_KEY');
    if (!paystackKey) {
      return new Response(JSON.stringify({ error: 'PAYSTACK_SECRET_KEY not configured' }), {
        status: 500,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const authHeader = req.headers.get('Authorization') ?? '';
    const userClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const {
      data: { user },
      error: authErr,
    } = await userClient.auth.getUser();

    if (authErr || !user) {
      return new Response(JSON.stringify({ error: 'Unauthorized' }), {
        status: 401,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const { productKey, successUrl, matchId, icebreakerText } = (await req.json()) as {
      productKey: ProductKey;
      successUrl?: string;
      matchId?: string;
      icebreakerText?: string;
    };

    const item = PRODUCT_CATALOG[productKey];
    if (!item) {
      return new Response(JSON.stringify({ error: 'Unknown productKey' }), {
        status: 400,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      });
    }

    const origin = req.headers.get('origin') || 'http://localhost:5173';
    const planCode = item.planEnvKey ? Deno.env.get(item.planEnvKey)?.trim() : '';

    const paystackBody: Record<string, unknown> = {
      email: user.email || `${user.id}@float.app`,
      amount: item.amountCents,
      currency: 'ZAR',
      callback_url: successUrl || `${origin}/?checkout=success`,
      metadata: {
        userId: user.id,
        productKey,
        productName: item.name,
        matchId: matchId || '',
        icebreakerText: icebreakerText ? icebreakerText.slice(0, 450) : '',
      },
    };

    if (planCode) {
      paystackBody.plan = planCode;
    }

    const res = await fetch('https://api.paystack.co/transaction/initialize', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${paystackKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(paystackBody),
    });

    const data = await res.json();
    if (!res.ok || !data?.status || !data?.data?.authorization_url) {
      return new Response(
        JSON.stringify({ error: data?.message || 'Paystack initialization failed' }),
        {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        }
      );
    }

    return new Response(
      JSON.stringify({
        url: data.data.authorization_url,
        reference: data.data.reference,
      }),
      {
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      }
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: (err as Error).message }), {
      status: 500,
      headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    });
  }
});
