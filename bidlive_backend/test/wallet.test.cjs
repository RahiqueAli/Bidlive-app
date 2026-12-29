const test = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {PGlite} = require('@electric-sql/pglite');
const express = require('express');
const {settle, quote, registerWallet} = require('../dist/wallet');

test('accept only exact, bounded USD and INR quotes', () => {
  assert.equal(quote('usd', 1000), 1000);
  assert.equal(quote('inr', 84000), 1000);
  for (const amount of [-1,0,99,1000001,NaN,Infinity,500.1,'1000']) {
    assert.equal(quote('usd', amount), null);
  }
  assert.equal(quote('inr',84001),null);
  assert.equal(quote('eur',100),null);
});

test('only one verified payment can post a wallet credit', async t => {
  const db = new PGlite();
  t.after(() => db.close());
  const pool = {query:async (sql,params) => {
    const r = await db.query(sql,params);
    return {rows:r.rows,rowCount:r.rows.length};
  }};
  const schema = readFileSync('schema.sql','utf8').replace(/CREATE EXTENSION[^;]+;/gi,'');
  await db.exec(schema);
  await db.exec(`
    INSERT INTO users(id,name,email,wallet_balance) VALUES ('u','Example','u@example.invalid',999);
    INSERT INTO wallet_checkouts(session_id,user_id,currency,amount_minor,usd_cents)
      VALUES ('cs_a','u','inr',84000,1000),('cs_b','u','inr',84000,1000);
  `);
  const paid = {id:'cs_a', livemode:true, status:'complete',mode:'payment',
    payment_status:'paid',client_reference_id:'u',currency:'inr',amount_total:84000,payment_intent:'pi_a'};
  for (const patch of [{livemode:false},{payment_status:'unpaid'},{status:'expired'},
    {amount_total:168000},{currency:'usd'},{client_reference_id:'other'},
    {id:'unknown'},{payment_intent:null},{mode:'setup'}]) {
    assert.equal(await settle(pool,{...paid,...patch}),false);
  }
  const balance = async () => Number((await db.query('SELECT verified_balance FROM users')).rows[0].verified_balance);
  assert.equal(await balance(),0);
  assert.deepEqual(await Promise.all([settle(pool,paid),settle(pool,paid)]),[true,false]);
  await assert.rejects(settle(pool,{...paid,id:'cs_b'}), {code:'23505'});
  assert.equal(await balance(),10);
  assert.equal((await db.query('SELECT * FROM transactions')).rows.length,1);
  assert.equal((await db.query("SELECT credited_at FROM wallet_checkouts WHERE session_id='cs_b'")).rows[0].credited_at,null);
});

test('reject unsigned webhooks before accessing Stripe or the database',async t => {
  process.env.JWT_SECRET='local-test';
  process.env.STRIPE_SECRET_KEY='sk_live_dummy';
  process.env.STRIPE_WEBHOOK_SECRET='whsec_dummy';
  process.env.PUBLIC_API_URL='https://example.invalid';
  const app=express();
  registerWallet(app,{});
  const server=app.listen(0,'127.0.0.1');
  t.after(()=>server.close());
  await new Promise(resolve=>server.once('listening',resolve));
  const r=await fetch('http://127.0.0.1:'+server.address().port+'/wallet/stripe/webhook',{
    method:'POST',headers:{'Content-Type':'application/json'},body:'{}'});
  assert.equal(r.status,400);
});
