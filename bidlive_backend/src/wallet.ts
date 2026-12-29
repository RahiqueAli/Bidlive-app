import Stripe from 'stripe';
import express, { Express } from 'express';
import { Pool } from 'pg';
import { AuthRequest, requireAuth } from './auth';

const inrPerDollar = 84;

export function quote(currency: string, amount: number) {
  if (!['usd', 'inr'].includes(currency) || !Number.isSafeInteger(amount)) return null;
  const factor = currency === 'inr' ? inrPerDollar : 1;
  if (amount < 100 * factor || amount > 1000000 * factor || amount % factor !== 0) return null;
  return amount / factor;
}

// Only called with a Checkout Session retrieved directly from Stripe.
// Claim the session and post the credit in one atomic database statement.
export async function settle(pool: Pool, session: Stripe.Checkout.Session) {
  if (session.livemode !== true || session.status !== 'complete' ||
      session.mode !== 'payment' || session.payment_status !== 'paid' ||
      typeof session.payment_intent !== 'string' || !session.payment_intent ||
      !session.client_reference_id || !session.amount_total || !session.currency) return false;
  const cents = quote(session.currency, session.amount_total);
  if (!cents) return false;
  const result = await pool.query(
    `WITH claim AS (
       UPDATE wallet_checkouts SET credited_at=NOW(), payment_intent=$2
       WHERE session_id=$1 AND user_id=$3 AND currency=$4 AND amount_minor=$5
         AND usd_cents=$6 AND credited_at IS NULL
       RETURNING user_id, usd_cents
     ), credit AS (
       UPDATE users u SET verified_balance=u.verified_balance + c.usd_cents / 100.0
       FROM claim c WHERE u.id=c.user_id RETURNING u.id, c.usd_cents
     )
     INSERT INTO transactions (user_id, type, amount, description)
       SELECT id, 'Verified top-up', usd_cents / 100.0, 'Stripe Checkout' FROM credit
       RETURNING id`,
    [session.id, session.payment_intent, session.client_reference_id,
     session.currency, session.amount_total, cents]);
  return result.rowCount === 1;
}

export function registerWallet(app: Express, pool: Pool) {
  const key = process.env.STRIPE_SECRET_KEY;
  const signingSecret = process.env.STRIPE_WEBHOOK_SECRET;
  const origin = process.env.PUBLIC_API_URL;
  const stripe = key?.startsWith('sk_live_') && signingSecret?.startsWith('whsec_')
    && origin?.startsWith('https://') && process.env.JWT_SECRET
    ? new Stripe(key) : null;

  // Register this route before express.json() so verification uses the original bytes.
  app.post('/wallet/stripe/webhook', express.raw({type:'application/json'}), async (req,res) => {
    if (!stripe || !signingSecret) return res.sendStatus(503);
    let event: Stripe.Event;
    try {
      event = stripe.webhooks.constructEvent(req.body, req.get('stripe-signature') ?? '', signingSecret);
    } catch {
      return res.sendStatus(400);
    }
    if (event.livemode && (event.type === 'checkout.session.completed' ||
        event.type === 'checkout.session.async_payment_succeeded')) {
      try {
        const session = await stripe.checkout.sessions.retrieve(event.data.object.id);
        await settle(pool, session);
      } catch {
        return res.sendStatus(500);
      }
    }
    return res.sendStatus(200);
  });

  app.get('/wallet/return', (_req, res) => {
    res.type('text').send('Return to BidLive and check your wallet. Funds are added only after payment verification.');
  });

  app.post('/wallet/checkout', express.json(), requireAuth, async (req: AuthRequest, res) => {
    if (!stripe || !origin) return res.status(503).json({error:'Live checkout is not configured.'});
    const { currency, amount_minor: amount } = req.body ?? {};
    const cents = quote(currency, amount);
    if (!cents) return res.status(400).json({error:'Invalid top-up amount.'});
    const user = req.user!.userId;
    if (user === 'local-demo') return res.sendStatus(403);
    try {
      const returnUrl = new URL('/wallet/return', origin).href;
      const session = await stripe.checkout.sessions.create({
        mode: 'payment', client_reference_id: user,
        success_url: returnUrl, cancel_url: returnUrl,
        allowed_payment_method_types: ['card'],
        line_items: [{quantity:1, price_data:{
          currency, unit_amount:amount, product_data:{name:'BidLive wallet top-up'}
        }}],
      });
      if (!session.livemode || !session.url) return res.sendStatus(502);
      await pool.query(
        'INSERT INTO wallet_checkouts(session_id,user_id,currency,amount_minor,usd_cents) VALUES ($1,$2,$3,$4,$5)',
        [session.id,user,currency,amount,cents]);
      return res.status(201).json({url:session.url, session_id:session.id});
    } catch {
      return res.status(502).json({error:'Checkout unavailable. No funds were added.'});
    }
  });

  // A closed browser, a redirect or an "I paid" button is never proof of payment.
  app.get('/wallet/checkout/:id', requireAuth, async (req: AuthRequest, res) => {
    if (!stripe) return res.sendStatus(503);
    try {
      const params = [req.params.id, req.user!.userId];
      const find = 'SELECT credited_at FROM wallet_checkouts WHERE session_id=$1 AND user_id=$2';
      const order = (await pool.query(find,params)).rows[0];
      if (!order) return res.sendStatus(404);
      if (!order.credited_at) {
        await settle(pool, await stripe.checkout.sessions.retrieve(String(req.params.id)));
      }
      return res.json({credited: !!(await pool.query(find,params)).rows[0].credited_at});
    } catch {
      return res.sendStatus(502);
    }
  });
}
