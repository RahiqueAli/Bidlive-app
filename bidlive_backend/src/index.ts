import { registerWallet } from './wallet';
import http from 'http';
import crypto from 'crypto';
import path from 'path';
import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import bcrypt from 'bcryptjs';
import { OAuth2Client } from 'google-auth-library';
import { WebSocketServer, WebSocket } from 'ws';
import { pool } from './db';
import { AuthRequest, requireAdmin, requireAuth, signToken } from './auth';

dotenv.config();

const app = express();
app.use(cors());
registerWallet(app, pool);
const listingJson = express.json({ limit: '3mb' });
app.post('/auctions', listingJson);
app.patch('/auctions/:id', listingJson);
app.use(express.json());
// Serve non-secret public runtime config for Flutter Web so dotenv.load() succeeds
app.get('/assets/.env', (req, res) => {
  const apiUrl = process.env.PUBLIC_API_URL || `https://${req.get('host')}`;
  const wsUrl = apiUrl.replace(/^http/, 'ws');
  const stripePub = process.env.STRIPE_PUBLISHABLE_KEY || '';
  res.type('text/plain').send(
    `API_BASE_URL=${apiUrl}\nWS_URL=${wsUrl}\nSTRIPE_PUBLISHABLE_KEY=${stripePub}\n`
  );
});

app.use(
  express.static(path.join(__dirname, '..', 'public'), {
    setHeaders: (res, filePath) => {
      if (
        filePath.endsWith('index.html') ||
        filePath.endsWith('flutter_service_worker.js') ||
        filePath.endsWith('flutter_bootstrap.js') ||
        filePath.endsWith('main.dart.js')
      ) {
        res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
      }
    },
  })
);

app.get(['/', '/demo.html'], (_req, res) => {
  res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
  res.sendFile(path.join(__dirname, '..', 'public', 'index.html'));
});

const server = http.createServer(app);
const wss = new WebSocketServer({ server });

function broadcast(event: string, payload: unknown) {
  const message = JSON.stringify({ event, payload });
  for (const client of wss.clients) {
    if (client.readyState === WebSocket.OPEN) {
      client.send(message);
    }
  }
}

wss.on('connection', (socket) => {
  socket.send(JSON.stringify({ event: 'connected', payload: { ok: true } }));
});

const PUBLIC_USER_COLS =
  'id, name, email, role, verified_balance, verified_balance AS wallet_balance, fcm_token, avatar_url, created_at';

const GOOGLE_CLIENT_ID =
  process.env.GOOGLE_CLIENT_ID ||
  '658694783987-teo4alpqaksvnbj00hnbmfpemh7q04t3.apps.googleusercontent.com';
const googleClient = new OAuth2Client(GOOGLE_CLIENT_ID);

// ─── Health ──────────────────────────────────────────────────────────────────

app.get('/health', async (_req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ ok: true, db: 'connected' });
  } catch (err) {
    console.error('Health check failed:', err);
    res.status(500).json({ ok: false, error: 'Database connection failed' });
  }
});

// ─── Auth ────────────────────────────────────────────────────────────────────

app.post('/auth/register', async (req, res) => {
  const { name, email, password } = req.body;
  if (!name || !email || !password || String(password).length < 6) {
    res.status(400).json({ error: 'Name, email, and password (6+ chars) are required' });
    return;
  }

  const normalizedEmail = String(email).trim().toLowerCase();
  if (normalizedEmail === 'demo@bidlive.app') {
    res.status(400).json({ error: 'Reserved demo address' });
    return;
  }
  try {
    const existing = await pool.query('SELECT id FROM users WHERE email = $1', [
      normalizedEmail,
    ]);
    if ((existing.rowCount ?? 0) > 0) {
      res.status(409).json({ error: 'Email is already registered' });
      return;
    }

    const id = crypto.randomUUID();
    const passwordHash = await bcrypt.hash(String(password), 10);
    const result = await pool.query(
      `INSERT INTO users (id, name, email, password_hash, role, wallet_balance)
       VALUES ($1, $2, $3, $4, 'user', 0.00)
       RETURNING ${PUBLIC_USER_COLS}`,
      [id, String(name).trim(), normalizedEmail, passwordHash]
    );

    const user = result.rows[0];
    const token = signToken({
      userId: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
    });
    res.status(201).json({ token, user });
  } catch (err) {
    console.error('POST /auth/register error:', err);
    res.status(500).json({ error: 'Registration failed' });
  }
});

app.post('/auth/login', async (req, res) => {
  const { email, password } = req.body;
  if (!email || !password) {
    res.status(400).json({ error: 'Email and password are required' });
    return;
  }

  const normalizedEmail = String(email).trim().toLowerCase();
  if (normalizedEmail === 'demo@bidlive.app') {
    res.status(400).json({ error: 'Reserved demo address' });
    return;
  }
  try {
    const result = await pool.query(
      `SELECT ${PUBLIC_USER_COLS}, password_hash FROM users WHERE email = $1`,
      [normalizedEmail]
    );
    if ((result.rowCount ?? 0) === 0) {
      res.status(401).json({ error: 'Invalid email or password' });
      return;
    }

    const row = result.rows[0];
    if (!row.password_hash) {
      res.status(401).json({ error: 'Password login not available for this account' });
      return;
    }

    const valid = await bcrypt.compare(String(password), row.password_hash);
    if (!valid) {
      res.status(401).json({ error: 'Invalid email or password' });
      return;
    }

    const { password_hash: _hash, ...user } = row;
    const token = signToken({
      userId: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
    });
    res.json({ token, user });
  } catch (err) {
    console.error('POST /auth/login error:', err);
    res.status(500).json({ error: 'Login failed' });
  }
});

app.post('/auth/google', async (req, res) => {
  const { idToken, accessToken } = req.body;
  if (!idToken && !accessToken) {
    res.status(400).json({ error: 'Google idToken or accessToken is required' });
    return;
  }

  try {
    let email: string | undefined;
    let name: string | undefined;
    let picture: string | null = null;

    if (idToken) {
      const ticket = await googleClient.verifyIdToken({
        idToken: String(idToken),
        audience: GOOGLE_CLIENT_ID,
      });
      const payload = ticket.getPayload();
      email = payload?.email;
      name = payload?.name;
      picture = payload?.picture ?? null;
    } else if (accessToken) {
      const infoRes = await fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
        headers: { Authorization: `Bearer ${String(accessToken)}` },
      });
      if (!infoRes.ok) {
        res.status(401).json({ error: 'Invalid Google access token' });
        return;
      }
      const info = (await infoRes.json()) as {
        email?: string;
        name?: string;
        picture?: string;
      };
      email = info.email;
      name = info.name;
      picture = info.picture ?? null;
    }

    if (!email) {
      res.status(401).json({ error: 'Unable to retrieve email from Google' });
      return;
    }

    const normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail === 'demo@bidlive.app') {
      res.status(400).json({ error: 'Reserved demo address' });
      return;
    }
    const displayName = (name || normalizedEmail.split('@')[0]).trim();

    const existing = await pool.query(
      `SELECT ${PUBLIC_USER_COLS} FROM users WHERE email = $1`,
      [normalizedEmail]
    );

    let user;
    if ((existing.rowCount ?? 0) > 0) {
      const updated = await pool.query(
        `UPDATE users
         SET avatar_url = COALESCE(avatar_url, $1)
         WHERE email = $2
         RETURNING ${PUBLIC_USER_COLS}`,
        [picture, normalizedEmail]
      );
      user = updated.rows[0];
    } else {
      const id = crypto.randomUUID();
      const inserted = await pool.query(
        `INSERT INTO users (id, name, email, role, wallet_balance, avatar_url)
         VALUES ($1, $2, $3, 'user', 0.00, $4)
         RETURNING ${PUBLIC_USER_COLS}`,
        [id, displayName, normalizedEmail, picture]
      );
      user = inserted.rows[0];
    }

    const token = signToken({
      userId: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
    });
    res.json({ token, user });
  } catch (err) {
    console.error('POST /auth/google error:', err);
    res.status(401).json({ error: 'Google Sign-In verification failed' });
  }
});

// Shared demo credentials are retired. Older clients must update.
app.post('/auth/demo', (_req, res) => {
  res.status(410).json({ error: 'Update BidLive to use the local demo.' });
});

app.get('/auth/me', requireAuth, async (req: AuthRequest, res) => {
  try {
    const result = await pool.query(
      `SELECT ${PUBLIC_USER_COLS} FROM users WHERE id = $1`,
      [req.user!.userId]
    );
    if ((result.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'User not found' });
      return;
    }
    res.json(result.rows[0]);
  } catch (err) {
    console.error('GET /auth/me error:', err);
    res.status(500).json({ error: 'Failed to load profile' });
  }
});

app.patch('/auth/me', requireAuth, async (req: AuthRequest, res) => {
  const { name, avatar_url, fcm_token } = req.body;
  try {
    const result = await pool.query(
      `UPDATE users
       SET name = COALESCE($1, name),
           avatar_url = COALESCE($2, avatar_url),
           fcm_token = COALESCE($3, fcm_token)
       WHERE id = $4
       RETURNING ${PUBLIC_USER_COLS}`,
      [name ?? null, avatar_url ?? null, fcm_token ?? null, req.user!.userId]
    );
    res.json(result.rows[0]);
  } catch (err) {
    console.error('PATCH /auth/me error:', err);
    res.status(500).json({ error: 'Failed to update profile' });
  }
});

// ─── Auctions ────────────────────────────────────────────────────────────────

// Retain legacy rows for audit, but exclude the former shared account from
// public results, price validation, watchlists and bidding history.
const demoIds = "(SELECT id FROM users WHERE id = 'demo-user-bidlive' OR email = 'demo@bidlive.app')";
const marketplace = `(
  SELECT a.id,a.seller_id,a.seller_name,a.seller_avatar_url,a.title,a.description,
         a.category,a.condition,a.image_urls,a.starting_price,a.reserve_price,
         a.buy_it_now_price,a.status,a.location,a.specifications,a.ending_soon_notified,
         a.start_time,a.end_time,a.created_at,
         CASE WHEN a.current_bidder_id IN ${demoIds}
              THEN COALESCE(top_bid.amount, a.starting_price) ELSE a.current_bid END AS current_bid,
         CASE WHEN a.current_bidder_id IN ${demoIds}
              THEN top_bid.bidder_id ELSE a.current_bidder_id END AS current_bidder_id,
         CASE WHEN a.current_bidder_id IN ${demoIds}
              THEN top_bid.bidder_name ELSE a.current_bidder_name END AS current_bidder_name,
         GREATEST(0, a.bid_count - (SELECT COUNT(*) FROM bids b
           WHERE b.auction_id = a.id AND b.bidder_id IN ${demoIds}))::int AS bid_count
  FROM auctions a
  LEFT JOIN LATERAL (
    SELECT amount,bidder_id,bidder_name FROM bids b
    WHERE b.auction_id = a.id AND b.bidder_id NOT IN ${demoIds}
    ORDER BY amount DESC, created_at DESC LIMIT 1
  ) top_bid ON a.current_bidder_id IN ${demoIds}
  WHERE a.seller_id NOT IN ${demoIds}
)`;

app.get('/auctions', async (req, res) => {
  const { status, category, q, seller_id } = req.query;
  const conditions: string[] = [];
  const params: unknown[] = [];

  if (status && typeof status === 'string') {
    params.push(status);
    conditions.push(`status = $${params.length}`);
  }
  if (category && typeof category === 'string' && category !== 'All') {
    params.push(category);
    conditions.push(`category = $${params.length}`);
  }
  if (seller_id && typeof seller_id === 'string') {
    params.push(seller_id);
    conditions.push(`seller_id = $${params.length}`);
  }
  if (q && typeof q === 'string' && q.trim().length > 0) {
    params.push(`%${q.trim()}%`);
    conditions.push(`(title ILIKE $${params.length} OR description ILIKE $${params.length})`);
  }

  const where = conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';
  try {
    const result = await pool.query(
      `SELECT * FROM ${marketplace} visible ${where} ORDER BY created_at DESC`,
      params
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /auctions error:', err);
    res.status(500).json({ error: 'Failed to fetch auctions' });
  }
});

app.get('/auctions/:id', async (req, res) => {
  try {
    const result = await pool.query(`SELECT * FROM ${marketplace} visible WHERE id = $1`, [
      req.params.id,
    ]);
    if ((result.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'Auction not found' });
      return;
    }
    res.json(result.rows[0]);
  } catch (err) {
    console.error('GET /auctions/:id error:', err);
    res.status(500).json({ error: 'Failed to fetch auction' });
  }
});

app.post('/auctions', requireAuth, async (req: AuthRequest, res) => {
  const {
    title,
    description,
    category,
    condition,
    image_urls,
    starting_price,
    reserve_price,
    buy_it_now_price,
    location,
    specifications,
    end_time,
    start_time,
  } = req.body;

  if (!title || starting_price == null || !end_time) {
    res.status(400).json({ error: 'Missing required auction fields' });
    return;
  }

  try {
    const startDate = start_time ? new Date(start_time) : new Date();
    const initialStatus = startDate > new Date() ? 'scheduled' : 'live';
    const result = await pool.query(
      `INSERT INTO auctions (
        seller_id, seller_name, title, description, category, condition,
        image_urls, starting_price, reserve_price, current_bid,
        buy_it_now_price, location, specifications, start_time, end_time, status
      ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$8,$10,$11,$12,$13,$14,$15)
      RETURNING *`,
      [
        req.user!.userId,
        req.user!.name,
        title,
        description ?? '',
        category ?? null,
        condition ?? 'used',
        image_urls ?? [],
        Number(starting_price),
        reserve_price != null ? Number(reserve_price) : null,
        buy_it_now_price != null ? Number(buy_it_now_price) : null,
        location ?? null,
        JSON.stringify(specifications ?? {}),
        startDate.toISOString(),
        end_time,
        initialStatus,
      ]
    );
    const auction = result.rows[0];
    broadcast('auction_created', auction);
    res.status(201).json(auction);
  } catch (err) {
    console.error('POST /auctions error:', err);
    res.status(500).json({ error: 'Failed to create auction' });
  }
});

app.patch('/auctions/:id', requireAuth, async (req: AuthRequest, res) => {
  const {
    title,
    description,
    category,
    condition,
    image_urls,
    reserve_price,
    buy_it_now_price,
    location,
    specifications,
    status,
  } = req.body;
  try {
    const existing = await pool.query('SELECT seller_id FROM auctions WHERE id = $1', [
      req.params.id,
    ]);
    if ((existing.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'Auction not found' });
      return;
    }
    if (
      existing.rows[0].seller_id !== req.user!.userId &&
      req.user!.role !== 'admin'
    ) {
      res.status(403).json({ error: 'Not authorized to update this auction' });
      return;
    }

    const result = await pool.query(
      `UPDATE auctions
       SET title = COALESCE($1, title),
           description = COALESCE($2, description),
           category = COALESCE($3, category),
           condition = COALESCE($4, condition),
           image_urls = COALESCE($5, image_urls),
           reserve_price = COALESCE($6, reserve_price),
           buy_it_now_price = COALESCE($7, buy_it_now_price),
           location = COALESCE($8, location),
           specifications = COALESCE($9, specifications),
           status = COALESCE($10, status)
       WHERE id = $11
       RETURNING *`,
      [
        title ?? null,
        description ?? null,
        category ?? null,
        condition ?? null,
        image_urls ?? null,
        reserve_price != null ? Number(reserve_price) : null,
        buy_it_now_price != null ? Number(buy_it_now_price) : null,
        location ?? null,
        specifications != null ? JSON.stringify(specifications) : null,
        status ?? null,
        req.params.id,
      ]
    );
    const visible = await pool.query(`SELECT * FROM ${marketplace} m WHERE id = $1`, [req.params.id]);
    if (visible.rows[0]) broadcast('auction_updated', visible.rows[0]);
    res.json(visible.rows[0] ?? { id: req.params.id });
  } catch (err) {
    console.error('PATCH /auctions/:id error:', err);
    res.status(500).json({ error: 'Failed to update auction' });
  }
});

app.delete('/auctions/:id', requireAuth, async (req: AuthRequest, res) => {
  try {
    const existing = await pool.query('SELECT seller_id FROM auctions WHERE id = $1', [
      req.params.id,
    ]);
    if ((existing.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'Auction not found' });
      return;
    }
    if (
      existing.rows[0].seller_id !== req.user!.userId &&
      req.user!.role !== 'admin'
    ) {
      res.status(403).json({ error: 'Not authorized to delete this auction' });
      return;
    }

    await pool.query('DELETE FROM auctions WHERE id = $1', [req.params.id]);
    broadcast('auction_deleted', { id: req.params.id });
    res.json({ ok: true });
  } catch (err) {
    console.error('DELETE /auctions/:id error:', err);
    res.status(500).json({ error: 'Failed to delete auction' });
  }
});

app.post('/auctions/:id/cancel', requireAuth, async (req: AuthRequest, res) => {
  try {
    const existing = await pool.query('SELECT seller_id FROM auctions WHERE id = $1', [
      req.params.id,
    ]);
    if ((existing.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'Auction not found' });
      return;
    }
    if (
      existing.rows[0].seller_id !== req.user!.userId &&
      req.user!.role !== 'admin'
    ) {
      res.status(403).json({ error: 'Not authorized to cancel this auction' });
      return;
    }

    const result = await pool.query(
      `UPDATE auctions SET status = 'cancelled' WHERE id = $1 RETURNING *`,
      [req.params.id]
    );
    const visible = await pool.query(`SELECT * FROM ${marketplace} m WHERE id = $1`, [req.params.id]);
    if (visible.rows[0]) broadcast('auction_updated', visible.rows[0]);
    res.json(visible.rows[0] ?? { id: req.params.id });
  } catch (err) {
    console.error('POST /auctions/:id/cancel error:', err);
    res.status(500).json({ error: 'Failed to cancel auction' });
  }
});

app.post('/auctions/:id/restart', requireAuth, async (req: AuthRequest, res) => {
  const { duration_hours = 24 } = req.body;
  try {
    const existing = await pool.query('SELECT seller_id FROM auctions WHERE id = $1', [
      req.params.id,
    ]);
    if ((existing.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'Auction not found' });
      return;
    }
    if (
      existing.rows[0].seller_id !== req.user!.userId &&
      req.user!.role !== 'admin'
    ) {
      res.status(403).json({ error: 'Not authorized to restart this auction' });
      return;
    }

    const hours = Math.max(1, Number(duration_hours) || 24);
    const result = await pool.query(
      `UPDATE auctions
       SET status = 'live',
           start_time = NOW(),
           end_time = NOW() + ($1 || ' hours')::INTERVAL
       WHERE id = $2
       RETURNING *`,
      [hours, req.params.id]
    );
    const visible = await pool.query(`SELECT * FROM ${marketplace} m WHERE id = $1`, [req.params.id]);
    if (visible.rows[0]) broadcast('auction_updated', visible.rows[0]);
    res.json(visible.rows[0] ?? { id: req.params.id });
  } catch (err) {
    console.error('POST /auctions/:id/restart error:', err);
    res.status(500).json({ error: 'Failed to restart auction' });
  }
});

// ─── Bids & Buy Now ──────────────────────────────────────────────────────────

// Public feed: project only the item, bid, time and registered display name.
// Never use the bidder's account ID, avatar, email or automatic bid limit here.
app.get('/bid-activity', async (_req, res) => {
  try {
    const result = await pool.query(
      `SELECT a.id AS auction_id, a.title, b.amount, b.created_at,
         CASE WHEN trim(u.name) = '' OR u.name ~* '(@|https?://|www[.]|([0-9][ .()+-]*){7})'
              THEN 'Bidder' ELSE trim(u.name) END AS bidder_name
       FROM bids b
       JOIN auctions a ON a.id = b.auction_id
       JOIN users u ON u.id = b.bidder_id
       WHERE a.status IN ('live', 'ended')
         AND a.seller_id NOT IN ${demoIds}
         AND b.bidder_id NOT IN ${demoIds}
         AND a.seller_id <> 'local-demo' AND b.bidder_id <> 'local-demo'
       ORDER BY b.created_at DESC, b.id DESC LIMIT 50`
    );
    res.setHeader('Cache-Control', 'no-store');
    res.json(result.rows);
  } catch (err) {
    console.error('GET /bid-activity error:', err);
    res.status(500).json({ error: 'Failed to fetch bid activity' });
  }
});

app.get('/auctions/:id/bids', async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT * FROM bids WHERE auction_id = $1 AND bidder_id NOT IN ${demoIds} ORDER BY amount DESC, created_at DESC`,
      [req.params.id]
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /auctions/:id/bids error:', err);
    res.status(500).json({ error: 'Failed to fetch bids' });
  }
});

app.post('/auctions/:id/bids', requireAuth, async (req: AuthRequest, res) => {
  const auctionId = req.params.id;
  const amount = Number(req.body.amount);

  if (!Number.isFinite(amount) || amount <= 0) {
    res.status(400).json({ error: 'Valid positive bid amount is required' });
    return;
  }

  const client = await pool.connect();
  try {
    await client.query('BEGIN');

    await client.query('SELECT id FROM auctions WHERE id = $1 FOR UPDATE', [auctionId]);
    const auctionRes = await client.query(
      `SELECT * FROM ${marketplace} visible WHERE id = $1`,
      [auctionId]
    );
    if ((auctionRes.rowCount ?? 0) === 0) {
      await client.query('ROLLBACK');
      res.status(404).json({ error: 'Auction not found' });
      return;
    }

    const auction = auctionRes.rows[0];
    if (auction.status !== 'live' || new Date(auction.end_time) <= new Date()) {
      await client.query('ROLLBACK');
      res.status(400).json({ error: 'Auction is not live' });
      return;
    }
    if (auction.seller_id === req.user!.userId) {
      await client.query('ROLLBACK');
      res.status(400).json({ error: 'You cannot bid on your own auction' });
      return;
    }

    const currentBid = Number(auction.current_bid);
    if (amount <= currentBid) {
      await client.query('ROLLBACK');
      res.status(400).json({ error: `Bid must be greater than ${currentBid}` });
      return;
    }

    const bidRes = await client.query(
      `INSERT INTO bids (auction_id, bidder_id, bidder_name, amount)
       VALUES ($1, $2, $3, $4)
       RETURNING *`,
      [auctionId, req.user!.userId, req.user!.name, amount]
    );

    const updatedRes = await client.query(
      `UPDATE auctions
       SET current_bid = $1,
           current_bidder_id = $2,
           current_bidder_name = $3,
           bid_count = bid_count + 1
       WHERE id = $4
       RETURNING *`,
      [amount, req.user!.userId, req.user!.name, auctionId]
    );

    let finalAuction = updatedRes.rows[0];
    let finalBid = bidRes.rows[0];

    // Auto-bid trigger (equivalent of Firebase Cloud Function autoBid)
    const autoBidRes = await client.query(
      `SELECT * FROM auto_bids
       WHERE auction_id = $1 AND user_id <> $2 AND max_amount >= $3
         AND user_id NOT IN ${demoIds}
       ORDER BY max_amount DESC, created_at ASC
       LIMIT 1`,
      [auctionId, req.user!.userId, amount + 1]
    );

    if ((autoBidRes.rowCount ?? 0) > 0) {
      const ab = autoBidRes.rows[0];
      const nextAmount = Math.min(Number(ab.max_amount), amount + 1);
      const autoBidInsert = await client.query(
        `INSERT INTO bids (auction_id, bidder_id, bidder_name, amount, is_auto_bid)
         VALUES ($1, $2, $3, $4, TRUE)
         RETURNING *`,
        [auctionId, ab.user_id, ab.user_name, nextAmount]
      );
      const autoAuctionUpdate = await client.query(
        `UPDATE auctions
         SET current_bid = $1,
             current_bidder_id = $2,
             current_bidder_name = $3,
             bid_count = bid_count + 1
         WHERE id = $4
         RETURNING *`,
        [nextAmount, ab.user_id, ab.user_name, auctionId]
      );
      finalAuction = autoAuctionUpdate.rows[0];
      finalBid = autoBidInsert.rows[0];

      await client.query(
        `INSERT INTO notifications (user_id, type, title, message, auction_id)
         VALUES ($1, 'outbid', 'You were outbid!', $2, $3)`,
        [
          req.user!.userId,
          `An auto-bid of ${nextAmount} topped your bid on "${auction.title}".`,
          auctionId,
        ]
      );
    } else if (auction.current_bidder_id && auction.current_bidder_id !== req.user!.userId) {
      // Notify previous highest bidder
      await client.query(
        `INSERT INTO notifications (user_id, type, title, message, auction_id)
         VALUES ($1, 'outbid', 'You were outbid!', $2, $3)`,
        [
          auction.current_bidder_id,
          `${req.user!.name} placed a higher bid of ${amount} on "${auction.title}".`,
          auctionId,
        ]
      );
    }

    await client.query('COMMIT');

    finalAuction.bid_count = auction.bid_count + (finalBid.is_auto_bid ? 2 : 1);
    const payload = { auction: finalAuction, bid: finalBid };
    broadcast('bid_placed', payload);
    res.status(201).json(payload);
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('POST /auctions/:id/bids error:', err);
    res.status(500).json({ error: 'Failed to place bid' });
  } finally {
    client.release();
  }
});

app.post('/auctions/:id/buy-now', requireAuth, async (req: AuthRequest, res) => {
  const auctionId = req.params.id;
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query('SELECT id FROM auctions WHERE id = $1 FOR UPDATE', [auctionId]);
    const auctionRes = await client.query(
      `SELECT * FROM ${marketplace} visible WHERE id = $1`,
      [auctionId]
    );
    if ((auctionRes.rowCount ?? 0) === 0) {
      await client.query('ROLLBACK');
      res.status(404).json({ error: 'Auction not found' });
      return;
    }

    const auction = auctionRes.rows[0];
    if (auction.status !== 'live') {
      await client.query('ROLLBACK');
      res.status(400).json({ error: 'Auction is not live' });
      return;
    }
    if (auction.buy_it_now_price == null) {
      await client.query('ROLLBACK');
      res.status(400).json({ error: 'Buy It Now is not available for this auction' });
      return;
    }
    if (auction.seller_id === req.user!.userId) {
      await client.query('ROLLBACK');
      res.status(400).json({ error: 'You cannot buy your own auction' });
      return;
    }

    const price = Number(auction.buy_it_now_price);
    const debit = await client.query(
      'UPDATE users SET verified_balance=verified_balance-$1 WHERE id=$2 AND verified_balance >= $1 AND $1::numeric > 0 RETURNING id',
      [price,req.user!.userId]);
    if (!debit.rowCount) {
      await client.query('ROLLBACK');
      res.status(400).json({error:'Insufficient verified balance.'});
      return;
    }
    const updatedRes = await client.query(
      `UPDATE auctions
       SET status = 'ended',
           end_time = NOW(),
           current_bid = $1,
           current_bidder_id = $2,
           current_bidder_name = $3,
           bid_count = bid_count + 1
       WHERE id = $4
       RETURNING *`,
      [price, req.user!.userId, req.user!.name, auctionId]
    );

    await client.query(
      `INSERT INTO transactions (user_id, auction_id, type, amount, description)
       VALUES ($1, $2, 'Wallet purchase', -$3::numeric, $4)`,
      [req.user!.userId, auctionId, price, `Buy It Now: ${auction.title}`]
    );

    await client.query('COMMIT');
    updatedRes.rows[0].bid_count = auction.bid_count + 1;
    broadcast('auction_ended', updatedRes.rows[0]);
    res.json(updatedRes.rows[0]);
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('POST /auctions/:id/buy-now error:', err);
    res.status(500).json({ error: 'Buy It Now failed' });
  } finally {
    client.release();
  }
});

// ─── Comments ────────────────────────────────────────────────────────────────

app.get('/auctions/:id/comments', async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT * FROM comments WHERE auction_id = $1 ORDER BY created_at DESC`,
      [req.params.id]
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /auctions/:id/comments error:', err);
    res.status(500).json({ error: 'Failed to fetch comments' });
  }
});

app.post('/auctions/:id/comments', requireAuth, async (req: AuthRequest, res) => {
  const { text } = req.body;
  if (!text || !String(text).trim()) {
    res.status(400).json({ error: 'Comment text is required' });
    return;
  }
  try {
    const result = await pool.query(
      `INSERT INTO comments (auction_id, user_id, user_name, text)
       VALUES ($1, $2, $3, $4)
       RETURNING *`,
      [req.params.id, req.user!.userId, req.user!.name, String(text).trim()]
    );
    broadcast('comment_added', result.rows[0]);
    res.status(201).json(result.rows[0]);
  } catch (err) {
    console.error('POST /auctions/:id/comments error:', err);
    res.status(500).json({ error: 'Failed to add comment' });
  }
});

// ─── Offers ──────────────────────────────────────────────────────────────────

app.get('/auctions/:id/offers', requireAuth, async (req, res) => {
  try {
    const result = await pool.query(
      `SELECT * FROM offers WHERE auction_id = $1 ORDER BY created_at DESC`,
      [req.params.id]
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /auctions/:id/offers error:', err);
    res.status(500).json({ error: 'Failed to fetch offers' });
  }
});

app.post('/auctions/:id/offers', requireAuth, async (req: AuthRequest, res) => {
  const amount = Number(req.body.amount);
  const note = req.body.note ?? null;
  if (!Number.isFinite(amount) || amount <= 0) {
    res.status(400).json({ error: 'Valid positive offer amount is required' });
    return;
  }
  try {
    const result = await pool.query(
      `INSERT INTO offers (auction_id, buyer_id, buyer_name, amount, note)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING *`,
      [req.params.id, req.user!.userId, req.user!.name, amount, note]
    );
    broadcast('offer_created', result.rows[0]);
    res.status(201).json(result.rows[0]);
  } catch (err) {
    console.error('POST /auctions/:id/offers error:', err);
    res.status(500).json({ error: 'Failed to create offer' });
  }
});

app.patch('/auctions/:id/offers/:offerId', requireAuth, async (req: AuthRequest, res) => {
  const { status } = req.body;
  if (!['accepted', 'rejected'].includes(status)) {
    res.status(400).json({ error: 'Status must be accepted or rejected' });
    return;
  }
  try {
    const auctionRes = await pool.query('SELECT seller_id FROM auctions WHERE id = $1', [
      req.params.id,
    ]);
    if ((auctionRes.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'Auction not found' });
      return;
    }
    if (
      auctionRes.rows[0].seller_id !== req.user!.userId &&
      req.user!.role !== 'admin'
    ) {
      res.status(403).json({ error: 'Only the seller or admin can respond to offers' });
      return;
    }

    const result = await pool.query(
      `UPDATE offers SET status = $1 WHERE id = $2 AND auction_id = $3 RETURNING *`,
      [status, req.params.offerId, req.params.id]
    );
    if ((result.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'Offer not found' });
      return;
    }
    broadcast('offer_updated', result.rows[0]);
    res.json(result.rows[0]);
  } catch (err) {
    console.error('PATCH /auctions/:id/offers/:offerId error:', err);
    res.status(500).json({ error: 'Failed to update offer' });
  }
});

// ─── Watchlist ───────────────────────────────────────────────────────────────

app.get('/watchlist', requireAuth, async (req: AuthRequest, res) => {
  try {
    const result = await pool.query(
      `SELECT a.* FROM watchlist w
       JOIN ${marketplace} a ON a.id = w.auction_id
       WHERE w.user_id = $1
       ORDER BY w.created_at DESC`,
      [req.user!.userId]
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /watchlist error:', err);
    res.status(500).json({ error: 'Failed to fetch watchlist' });
  }
});

app.post('/watchlist/:auctionId', requireAuth, async (req: AuthRequest, res) => {
  try {
    await pool.query(
      `INSERT INTO watchlist (user_id, auction_id)
       VALUES ($1, $2)
       ON CONFLICT (user_id, auction_id) DO NOTHING`,
      [req.user!.userId, req.params.auctionId]
    );
    res.status(201).json({ ok: true });
  } catch (err) {
    console.error('POST /watchlist/:auctionId error:', err);
    res.status(500).json({ error: 'Failed to add to watchlist' });
  }
});

app.delete('/watchlist/:auctionId', requireAuth, async (req: AuthRequest, res) => {
  try {
    await pool.query(
      `DELETE FROM watchlist WHERE user_id = $1 AND auction_id = $2`,
      [req.user!.userId, req.params.auctionId]
    );
    res.json({ ok: true });
  } catch (err) {
    console.error('DELETE /watchlist/:auctionId error:', err);
    res.status(500).json({ error: 'Failed to remove from watchlist' });
  }
});

app.post('/auctions/:id/auto-bid', requireAuth, async (req: AuthRequest, res) => {
  const maxAmount = Number(req.body.max_amount);
  if (!Number.isFinite(maxAmount) || maxAmount <= 0) {
    res.status(400).json({ error: 'Valid positive max_amount is required' });
    return;
  }

  try {
    const auctionRes = await pool.query(`SELECT * FROM ${marketplace} visible WHERE id = $1`, [
      req.params.id,
    ]);
    if ((auctionRes.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'Auction not found' });
      return;
    }
    const auction = auctionRes.rows[0];
    if (auction.status !== 'live') {
      res.status(400).json({ error: 'Auction is not live' });
      return;
    }
    if (maxAmount <= Number(auction.current_bid)) {
      res.status(400).json({
        error: `Auto-bid max must be greater than current bid (${auction.current_bid})`,
      });
      return;
    }

    const result = await pool.query(
      `INSERT INTO auto_bids (auction_id, user_id, user_name, max_amount, updated_at)
       VALUES ($1, $2, $3, $4, NOW())
       ON CONFLICT (auction_id, user_id)
       DO UPDATE SET max_amount = EXCLUDED.max_amount, updated_at = NOW()
       RETURNING *`,
      [req.params.id, req.user!.userId, req.user!.name, maxAmount]
    );
    res.status(201).json(result.rows[0]);
  } catch (err) {
    console.error('POST /auctions/:id/auto-bid error:', err);
    res.status(500).json({ error: 'Failed to set auto-bid' });
  }
});

app.get('/users/me/bid-auctions', requireAuth, async (req: AuthRequest, res) => {
  try {
    const result = await pool.query(
      `SELECT DISTINCT a.* FROM ${marketplace} a
       JOIN bids b ON b.auction_id = a.id
       WHERE b.bidder_id = $1
       ORDER BY a.created_at DESC`,
      [req.user!.userId]
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /users/me/bid-auctions error:', err);
    res.status(500).json({ error: 'Failed to fetch user bid auctions' });
  }
});

// ─── Wallet ──────────────────────────────────────────────────────────────────

// Older clients cannot fund or cash out a wallet by asserting an amount.
app.post(['/wallet/top-up', '/wallet/withdraw'], requireAuth, (_req, res) => {
  res.status(410).json({error: 'Direct balance changes are disabled.'});
});

app.get('/transactions', requireAuth, async (req: AuthRequest, res) => {
  try {
    const result = await pool.query(
      `SELECT * FROM transactions WHERE user_id = $1 AND type IN ('Verified top-up','Wallet purchase') ORDER BY created_at DESC`,
      [req.user!.userId]
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /transactions error:', err);
    res.status(500).json({ error: 'Failed to fetch transactions' });
  }
});

app.get('/notifications', requireAuth, async (req: AuthRequest, res) => {
  try {
    const result = await pool.query(
      `SELECT * FROM notifications WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50`,
      [req.user!.userId]
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /notifications error:', err);
    res.status(500).json({ error: 'Failed to fetch notifications' });
  }
});

app.patch('/notifications/:id/read', requireAuth, async (req: AuthRequest, res) => {
  try {
    const result = await pool.query(
      `UPDATE notifications SET is_read = TRUE
       WHERE id = $1 AND user_id = $2
       RETURNING *`,
      [req.params.id, req.user!.userId]
    );
    res.json(result.rows[0] ?? null);
  } catch (err) {
    console.error('PATCH /notifications/:id/read error:', err);
    res.status(500).json({ error: 'Failed to update notification' });
  }
});

app.post('/notifications/read-all', requireAuth, async (req: AuthRequest, res) => {
  try {
    await pool.query(
      `UPDATE notifications SET is_read = TRUE WHERE user_id = $1 AND is_read = FALSE`,
      [req.user!.userId]
    );
    res.json({ ok: true });
  } catch (err) {
    console.error('POST /notifications/read-all error:', err);
    res.status(500).json({ error: 'Failed to mark notifications read' });
  }
});

// ─── Admin ───────────────────────────────────────────────────────────────────

app.get('/admin/users', requireAdmin, async (_req, res) => {
  try {
    const result = await pool.query(
      `SELECT ${PUBLIC_USER_COLS} FROM users ORDER BY created_at DESC`
    );
    res.json(result.rows);
  } catch (err) {
    console.error('GET /admin/users error:', err);
    res.status(500).json({ error: 'Failed to fetch users' });
  }
});

app.patch('/admin/users/:id/role', requireAdmin, async (req, res) => {
  const { role } = req.body;
  if (!['user', 'admin'].includes(role)) {
    res.status(400).json({ error: 'Role must be user or admin' });
    return;
  }
  try {
    const result = await pool.query(
      `UPDATE users SET role = $1 WHERE id = $2 RETURNING ${PUBLIC_USER_COLS}`,
      [role, req.params.id]
    );
    if ((result.rowCount ?? 0) === 0) {
      res.status(404).json({ error: 'User not found' });
      return;
    }
    res.json(result.rows[0]);
  } catch (err) {
    console.error('PATCH /admin/users/:id/role error:', err);
    res.status(500).json({ error: 'Failed to update role' });
  }
});

app.patch('/admin/users/:id/balance', requireAdmin, (_req, res) => {
  res.status(410).json({error: 'Manual balance edits are disabled.'});
});

async function ensureSchema() {
  try {
    await pool.query(`
      ALTER TABLE users ADD COLUMN IF NOT EXISTS verified_balance NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (verified_balance >= 0);
      CREATE TABLE IF NOT EXISTS wallet_checkouts (
        session_id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL REFERENCES users(id),
        currency TEXT NOT NULL CHECK (currency IN ('usd','inr')),
        amount_minor INTEGER NOT NULL CHECK (amount_minor > 0),
        usd_cents INTEGER NOT NULL CHECK (usd_cents BETWEEN 100 AND 1000000),
        payment_intent TEXT UNIQUE,
        credited_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      );
      ALTER TABLE auctions ADD COLUMN IF NOT EXISTS seller_name TEXT;
      ALTER TABLE auctions ADD COLUMN IF NOT EXISTS seller_avatar_url TEXT;
      ALTER TABLE auctions ADD COLUMN IF NOT EXISTS condition TEXT NOT NULL DEFAULT 'used';
      ALTER TABLE auctions ADD COLUMN IF NOT EXISTS reserve_price NUMERIC(12, 2);
      ALTER TABLE auctions ADD COLUMN IF NOT EXISTS location TEXT;
      ALTER TABLE auctions ADD COLUMN IF NOT EXISTS specifications JSONB NOT NULL DEFAULT '{}'::jsonb;
      ALTER TABLE auctions ADD COLUMN IF NOT EXISTS ending_soon_notified BOOLEAN NOT NULL DEFAULT FALSE;
      CREATE TABLE IF NOT EXISTS auto_bids (
        auction_id UUID NOT NULL REFERENCES auctions(id) ON DELETE CASCADE,
        user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        user_name TEXT NOT NULL,
        max_amount NUMERIC(12, 2) NOT NULL CHECK (max_amount > 0),
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        PRIMARY KEY (auction_id, user_id)
      );
      CREATE INDEX IF NOT EXISTS idx_bids_bidder ON bids(bidder_id);
    `);
  } catch (err) {
    console.error('ensureSchema error:', err);
  }
}

// ─── Background jobs (equivalent of Firebase Pub/Sub Functions) ──────────────

async function runAuctionScheduler() {
  try {
    // 1. Start scheduled auctions (onAuctionStart)
    const started = await pool.query(
      `UPDATE auctions
       SET status = 'live'
       WHERE status = 'scheduled' AND start_time <= NOW()
       RETURNING *`
    );
    for (const auction of started.rows) {
      const visible = await pool.query(`SELECT * FROM ${marketplace} m WHERE id = $1`, [auction.id]);
      if (visible.rows[0]) broadcast('auction_updated', visible.rows[0]);
    }

    // 2. Ending-soon reminders (sendEndingSoonReminders — within 30 mins)
    const endingSoon = await pool.query(
      `UPDATE auctions
       SET ending_soon_notified = TRUE
       WHERE status = 'live'
         AND ending_soon_notified = FALSE
         AND end_time <= NOW() + INTERVAL '30 minutes'
         AND end_time > NOW()
       RETURNING *`
    );
    for (const row of endingSoon.rows) {
      const auction = (await pool.query(`SELECT * FROM ${marketplace} m WHERE id = $1`, [row.id])).rows[0];
      if (!auction) continue;
      const watchers = await pool.query(
        `SELECT DISTINCT user_id FROM watchlist WHERE auction_id = $1`,
        [auction.id]
      );
      const notifyIds = new Set<string>(watchers.rows.map((r) => r.user_id));
      if (auction.current_bidder_id) notifyIds.add(auction.current_bidder_id);
      for (const uid of notifyIds) {
        await pool.query(
          `INSERT INTO notifications (user_id, type, title, message, auction_id)
           VALUES ($1, 'endingSoon', 'Auction ending soon!', $2, $3)`,
          [uid, `"${auction.title}" ends in less than 30 minutes.`, auction.id]
        );
      }
    }

    // 3. Close expired live auctions (onAuctionEnd)
    const ended = await pool.query(
      `UPDATE auctions
       SET status = 'ended'
       WHERE status = 'live' AND end_time <= NOW()
       RETURNING *`
    );
    for (const row of ended.rows) {
      const auction = (await pool.query(`SELECT * FROM ${marketplace} m WHERE id = $1`, [row.id])).rows[0];
      if (!auction) continue;
      if (auction.current_bidder_id) {
        await pool.query(
          `INSERT INTO notifications (user_id, type, title, message, auction_id)
           VALUES ($1, 'auctionWon', 'You won an auction!', $2, $3)`,
          [
            auction.current_bidder_id,
            `Congratulations! You won "${auction.title}" for ${auction.current_bid}.`,
            auction.id,
          ]
        );
      }
      broadcast('auction_ended', auction);
    }
  } catch (err) {
    console.error('runAuctionScheduler error:', err);
  }
}

setInterval(runAuctionScheduler, 30_000);

const port = Number(process.env.PORT) || 3000;
server.listen(port, () => {
  console.log(`BidLive backend listening on port ${port}`);
  ensureSchema();
});
