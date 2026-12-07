# FLOAT — Intentional Dating App (Supabase + Paystack + Vercel)

## Local Development

In Windows PowerShell (if `npm.ps1` is blocked by execution policy, use `npm.cmd` / `npx.cmd`):

```powershell
npm.cmd install
npm.cmd run dev
```

Run checks:

```powershell
npm.cmd run typecheck
npm.cmd test
npm.cmd run build
```

---

## Shipping to Production (Supabase + Paystack + Vercel)

### 1. Push Database Schema, RLS & RPCs to Supabase

```powershell
npx.cmd supabase login
npx.cmd supabase link --project-ref jplqvwjhswrhlcboizfr
npx.cmd supabase db push --remote
```

### 2. Configure Edge Function Secrets & Deploy Functions

Set your server-side secrets in Supabase (never put these in `.env.local` or Vercel `VITE_*` variables):

```powershell
npx.cmd supabase secrets set GEMINI_API_KEY=your_gemini_api_key PAYSTACK_SECRET_KEY=sk_live_or_test_...
```

*(Optional: if you create a recurring Paystack Plan for FLOAT+ Monthly auto-renewal, also set `PAYSTACK_PLAN_FLOAT_PLUS_MONTHLY=PLN_...`.)*

Deploy the 3 Edge Functions:

```powershell
npx.cmd supabase functions deploy ai-compatibility
npx.cmd supabase functions deploy create-checkout
npx.cmd supabase functions deploy paystack-webhook --no-verify-jwt
```

### 3. Configure Paystack Webhook

In the Paystack Dashboard → Settings → API Keys & Webhooks:
- **Webhook URL**: `https://jplqvwjhswrhlcboizfr.supabase.co/functions/v1/paystack-webhook`
- Paystack signs every `charge.success` event with `x-paystack-signature` using your `PAYSTACK_SECRET_KEY`.

### 4. Configure Supabase Auth URLs

In Supabase Dashboard → Authentication → URL Configuration:
- Set **Site URL** to your Vercel domain (e.g. `https://your-app.vercel.app`)
- Add `http://localhost:5173` and `https://your-app.vercel.app/**` to **Redirect URLs**.

### 5. Deploy Frontend to Vercel

Set these Environment Variables in Vercel Project Settings:
- `VITE_SUPABASE_URL` = `https://jplqvwjhswrhlcboizfr.supabase.co`
- `VITE_SUPABASE_PUBLISHABLE_KEY` = `sb_publishable_I5IOos6AJkwT8ID0a-Fe2w_xDSqyipZ`
- `VITE_ENABLE_SANDBOX` = `false` (hides `DevPanel` and local seeded sign-in in production)

Then deploy with `vercel --prod` or connect your Git repository in Vercel.




