/**
 * One-time migration script: Firebase Firestore -> Neon PostgreSQL
 *
 * Usage:
 * 1. Download your Firebase service account JSON from:
 *    Firebase Console -> Project Settings -> Service accounts -> Generate new private key
 * 2. Save it as: bidlive_backend/serviceAccountKey.json (already gitignored!)
 * 3. Install firebase-admin temporarily (if not installed):
 *    npm install --prefix bidlive_backend --no-save firebase-admin
 * 4. Run:
 *    node bidlive_backend/scripts/migrate_firebase_to_neon.js
 */

const path = require('path');
const fs = require('fs');
const crypto = require('crypto');
const { Pool } = require('pg');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

const keyPath = path.join(__dirname, '..', 'serviceAccountKey.json');
if (!fs.existsSync(keyPath)) {
  console.error('Missing bidlive_backend/serviceAccountKey.json');
  console.error('Download it from Firebase Console -> Project Settings -> Service accounts.');
  process.exit(1);
}

let firestore;
try {
  const { initializeApp, cert } = require('firebase-admin/app');
  const { getFirestore } = require('firebase-admin/firestore');
  initializeApp({ credential: cert(require(keyPath)) });
  firestore = getFirestore();
} catch (err) {
  console.error('Failed to initialize firebase-admin:', err.message);
  process.exit(1);
}
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: process.env.DATABASE_URL?.includes('localhost')
    ? false
    : { rejectUnauthorized: false },
});

function toDate(val) {
  if (!val) return new Date();
  if (typeof val.toDate === 'function') return val.toDate();
  if (val instanceof Date) return val;
  return new Date(val);
}

function isUuid(s) {
  return typeof s === 'string' &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(s);
}

function stableUuid(seed) {
  if (isUuid(seed)) return seed;
  const hash = crypto.createHash('sha1').update(String(seed)).digest('hex');
  return [
    hash.slice(0, 8),
    hash.slice(8, 12),
    '5' + hash.slice(13, 16),
    'a' + hash.slice(17, 20),
    hash.slice(20, 32),
  ].join('-');
}

async function run() {
  console.log('Starting Firebase Firestore -> Neon migration...');

  // 1. Users (map Firebase uid -> Neon id, reusing existing row if email matches)
  const usersSnap = await firestore.collection('users').get();
  const userIdMap = new Map();
  let userCount = 0;
  for (const doc of usersSnap.docs) {
    const d = doc.data();
    const email = (d.email || `${doc.id}@migrated.local`).toLowerCase();
    const existingByEmail = await pool.query(
      'SELECT id FROM users WHERE email = $1',
      [email]
    );
    if (existingByEmail.rowCount > 0) {
      const neonId = existingByEmail.rows[0].id;
      userIdMap.set(doc.id, neonId);
      await pool.query(
        `UPDATE users
         SET role = CASE WHEN $1 = 'admin' THEN 'admin' ELSE role END,
             wallet_balance = GREATEST(wallet_balance, $2),
             avatar_url = COALESCE(avatar_url, $3)
         WHERE id = $4`,
        [
          d.role === 'admin' ? 'admin' : d.role === 'seller' ? 'seller' : 'user',
          Number(d.walletBalance || 0),
          d.avatarUrl || null,
          neonId,
        ]
      );
      userCount++;
      continue;
    }

    await pool.query(
      `INSERT INTO users (id, name, email, role, wallet_balance, fcm_token, avatar_url, created_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
       ON CONFLICT (id) DO UPDATE SET
         name = EXCLUDED.name,
         role = EXCLUDED.role,
         wallet_balance = EXCLUDED.wallet_balance,
         avatar_url = COALESCE(EXCLUDED.avatar_url, users.avatar_url)`,
      [
        doc.id,
        d.name || email.split('@')[0],
        email,
        d.role === 'admin' ? 'admin' : d.role === 'seller' ? 'seller' : 'user',
        Number(d.walletBalance || 0),
        d.fcmToken || null,
        d.avatarUrl || null,
        toDate(d.createdAt),
      ]
    );
    userIdMap.set(doc.id, doc.id);
    userCount++;
  }
  const mapUid = (uid) => (uid ? userIdMap.get(uid) || uid : null);
  console.log(`Migrated/linked ${userCount} users.`);

  // 2. Auctions + subcollections (bids, comments, offers)
  const auctionsSnap = await firestore.collection('auctions').get();
  let auctionCount = 0;
  let bidCount = 0;
  let commentCount = 0;
  let offerCount = 0;

  for (const doc of auctionsSnap.docs) {
    const d = doc.data();
    const auctionId = stableUuid(doc.id);
    const sellerId = mapUid(d.sellerId);
    if (!sellerId) continue;

    // Ensure seller row exists
    const sellerCheck = await pool.query('SELECT id FROM users WHERE id = $1', [sellerId]);
    if (sellerCheck.rowCount === 0) continue;

    const currentBidderId = mapUid(d.currentBidderId);
    const bidderCheck = currentBidderId
      ? await pool.query('SELECT id FROM users WHERE id = $1', [currentBidderId])
      : { rowCount: 0 };

    await pool.query(
      `INSERT INTO auctions (
         id, seller_id, seller_name, seller_avatar_url, title, description,
         category, condition, image_urls, starting_price, reserve_price,
         buy_it_now_price, current_bid, current_bidder_id, current_bidder_name,
         bid_count, status, location, specifications, start_time, end_time, created_at
       ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22)
       ON CONFLICT (id) DO UPDATE SET
         current_bid = EXCLUDED.current_bid,
         bid_count = EXCLUDED.bid_count,
         status = EXCLUDED.status,
         end_time = EXCLUDED.end_time`,
      [
        auctionId,
        sellerId,
        d.sellerName || null,
        d.sellerAvatarUrl || null,
        d.title || 'Untitled Auction',
        d.description || '',
        d.category || 'Other',
        d.condition || 'used',
        Array.isArray(d.images) ? d.images : [],
        Number(d.startingBid || 0),
        d.reservePrice != null ? Number(d.reservePrice) : null,
        d.buyItNowPrice != null ? Number(d.buyItNowPrice) : null,
        Number(d.currentBid ?? d.startingBid ?? 0),
        bidderCheck.rowCount > 0 ? currentBidderId : null,
        d.currentBidderName || null,
        Number(d.bidCount || 0),
        d.status || 'live',
        d.location || null,
        JSON.stringify(d.specifications || {}),
        toDate(d.startTime),
        toDate(d.endTime),
        toDate(d.createdAt),
      ]
    );
    auctionCount++;

    // Bids subcollection
    const bidsSnap = await doc.ref.collection('bids').get();
    for (const b of bidsSnap.docs) {
      const bd = b.data();
      const bidderId = mapUid(bd.bidderId);
      if (!bidderId) continue;
      const bExists = await pool.query('SELECT id FROM users WHERE id = $1', [bidderId]);
      if (bExists.rowCount === 0) continue;
      await pool.query(
        `INSERT INTO bids (id, auction_id, bidder_id, bidder_name, amount, is_auto_bid, created_at)
         VALUES ($1,$2,$3,$4,$5,$6,$7)
         ON CONFLICT (id) DO NOTHING`,
        [
          stableUuid(`bid:${doc.id}:${b.id}`),
          auctionId,
          bidderId,
          bd.bidderName || 'Bidder',
          Number(bd.amount || 0),
          bd.isAutoBid === true,
          toDate(bd.timestamp || bd.createdAt),
        ]
      );
      bidCount++;
    }

    // Comments subcollection
    const commentsSnap = await doc.ref.collection('comments').get();
    for (const c of commentsSnap.docs) {
      const cd = c.data();
      const commentUserId = mapUid(cd.userId);
      if (!commentUserId || !cd.text) continue;
      const cExists = await pool.query('SELECT id FROM users WHERE id = $1', [commentUserId]);
      if (cExists.rowCount === 0) continue;
      await pool.query(
        `INSERT INTO comments (id, auction_id, user_id, user_name, text, created_at)
         VALUES ($1,$2,$3,$4,$5,$6)
         ON CONFLICT (id) DO NOTHING`,
        [
          stableUuid(`comment:${doc.id}:${c.id}`),
          auctionId,
          commentUserId,
          cd.userName || 'User',
          String(cd.text),
          toDate(cd.timestamp || cd.createdAt),
        ]
      );
      commentCount++;
    }

    // Offers subcollection
    const offersSnap = await doc.ref.collection('offers').get();
    for (const o of offersSnap.docs) {
      const od = o.data();
      const buyerId = mapUid(od.buyerId);
      if (!buyerId) continue;
      const oExists = await pool.query('SELECT id FROM users WHERE id = $1', [buyerId]);
      if (oExists.rowCount === 0) continue;
      await pool.query(
        `INSERT INTO offers (id, auction_id, buyer_id, buyer_name, amount, note, status, created_at)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
         ON CONFLICT (id) DO NOTHING`,
        [
          stableUuid(`offer:${doc.id}:${o.id}`),
          auctionId,
          buyerId,
          od.buyerName || 'Buyer',
          Number(od.amount || 0),
          od.note || null,
          od.status || 'pending',
          toDate(od.timestamp || od.createdAt),
        ]
      );
      offerCount++;
    }
  }
  console.log(`Migrated ${auctionCount} auctions, ${bidCount} bids, ${commentCount} comments, ${offerCount} offers.`);

  // 3. Watchlist subcollections
  let watchCount = 0;
  for (const userDoc of usersSnap.docs) {
    const wlUserId = mapUid(userDoc.id);
    const wlSnap = await userDoc.ref.collection('watchlist').get();
    for (const w of wlSnap.docs) {
      const auctionId = stableUuid(w.id);
      const exists = await pool.query('SELECT id FROM auctions WHERE id = $1', [auctionId]);
      if (exists.rowCount === 0) continue;
      await pool.query(
        `INSERT INTO watchlist (user_id, auction_id) VALUES ($1,$2) ON CONFLICT DO NOTHING`,
        [wlUserId, auctionId]
      );
      watchCount++;
    }
  }
  console.log(`Migrated ${watchCount} watchlist entries.`);

  // 4. Transactions
  const txSnap = await firestore.collection('transactions').get();
  let txCount = 0;
  for (const t of txSnap.docs) {
    const td = t.data();
    const txUserId = mapUid(td.userId);
    if (!txUserId) continue;
    const uExists = await pool.query('SELECT id FROM users WHERE id = $1', [txUserId]);
    if (uExists.rowCount === 0) continue;
    await pool.query(
      `INSERT INTO transactions (id, user_id, type, amount, description, created_at)
       VALUES ($1,$2,$3,$4,$5,$6)
       ON CONFLICT (id) DO NOTHING`,
      [
        stableUuid(`tx:${t.id}`),
        txUserId,
        td.type || 'Transaction',
        Number(td.amount || 0),
        td.status || null,
        toDate(td.date || td.createdAt),
      ]
    );
    txCount++;
  }
  console.log(`Migrated ${txCount} transactions.`);

  // 5. Notifications
  const notifSnap = await firestore.collection('notifications').get();
  let notifCount = 0;
  for (const n of notifSnap.docs) {
    const nd = n.data();
    const notifUserId = mapUid(nd.userId);
    if (!notifUserId) continue;
    const uExists = await pool.query('SELECT id FROM users WHERE id = $1', [notifUserId]);
    if (uExists.rowCount === 0) continue;
    await pool.query(
      `INSERT INTO notifications (id, user_id, type, title, message, is_read, created_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7)
       ON CONFLICT (id) DO NOTHING`,
      [
        stableUuid(`notif:${n.id}`),
        notifUserId,
        nd.type || 'general',
        nd.title || '',
        nd.subtitle || nd.message || '',
        nd.isRead === true,
        toDate(nd.timestamp || nd.createdAt),
      ]
    );
    notifCount++;
  }
  console.log(`Migrated ${notifCount} notifications.`);
  console.log('Migration complete!');
}

run()
  .catch((err) => {
    console.error('Migration failed:', err);
    process.exit(1);
  })
  .finally(async () => {
    await pool.end();
    process.exit(0);
  });
