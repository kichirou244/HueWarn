import { createHash, createHmac, timingSafeEqual } from 'node:crypto';
import { NextFunction, Request, RequestHandler, Response } from 'express';
import { AppConfig } from '../config/environment.js';
import { SqliteDatabase } from '../database/sqlite.js';

interface RawBodyRequest extends Request {
  rawBody?: Buffer;
}

/**
 * API authentication for /api/*:
 *  - x-api-key: public app identifier
 *  - x-nonce / x-timestamp / x-signature: HMAC-SHA256 over the request
 *  - a signature (nonce) is accepted exactly once; no time window is used.
 *  - per-IP + per-key rate limiting and an optional blocked-IP list.
 */
export function createAuthMiddleware(
  config: AppConfig,
  db: SqliteDatabase
): RequestHandler {
  const rateHits = new Map<string, number[]>();
  const insertNonce = db.connection.prepare(
    'INSERT INTO auth_nonces (nonce, used_at) VALUES (?, ?)'
  );

  return (req: Request, res: Response, next: NextFunction): void => {
    const ip = req.ip || req.socket.remoteAddress || 'unknown';
    const apiKeyHeader = req.get('x-api-key') || '';

    if (config.auth.blockedIps.includes(ip)) {
      res.status(403).json({ success: false, error: 'Client IP is blocked' });
      return;
    }

    const now = Date.now();
    const bucketKey = `${ip}:${apiKeyHeader}`;
    const hits = (rateHits.get(bucketKey) ?? []).filter(
      (at) => now - at < config.auth.rateLimitWindowMs
    );
    if (hits.length >= config.auth.rateLimitMax) {
      res.status(429).json({ success: false, error: 'Too many requests' });
      return;
    }
    hits.push(now);
    rateHits.set(bucketKey, hits);
    if (rateHits.size > 5000) {
      for (const [key, times] of rateHits) {
        const alive = times.filter((at) => now - at < config.auth.rateLimitWindowMs);
        if (alive.length > 0) rateHits.set(key, alive);
        else rateHits.delete(key);
      }
    }

    if (!config.auth.apiKey || !config.auth.apiSecret) {
      res.status(500).json({ success: false, error: 'API authentication is not configured' });
      return;
    }
    if (!safeEqual(apiKeyHeader, config.auth.apiKey)) {
      res.status(401).json({ success: false, error: 'Invalid API key' });
      return;
    }

    const nonce = req.get('x-nonce') || '';
    const timestamp = req.get('x-timestamp') || '';
    const signature = req.get('x-signature') || '';
    if (!nonce || !timestamp || !signature) {
      res.status(401).json({ success: false, error: 'Missing request signature' });
      return;
    }

    const rawBody = (req as RawBodyRequest).rawBody ?? Buffer.from('');
    const bodyHash = createHash('sha256').update(rawBody).digest('hex');
    const canonical = [
      req.method.toUpperCase(),
      req.originalUrl,
      bodyHash,
      nonce,
      timestamp,
    ].join('\n');
    const expected = createHmac('sha256', config.auth.apiSecret)
      .update(canonical)
      .digest('hex');

    if (!safeEqual(signature, expected)) {
      res.status(401).json({ success: false, error: 'Invalid request signature' });
      return;
    }

    // Single use: a replayed signature is rejected even with the same key.
    try {
      insertNonce.run(nonce, new Date().toISOString());
    } catch {
      res.status(401).json({ success: false, error: 'Signature already used' });
      return;
    }

    next();
  };
}

function safeEqual(left: string, right: string): boolean {
  const a = Buffer.from(left);
  const b = Buffer.from(right);
  if (a.length !== b.length) return false;
  return timingSafeEqual(a, b);
}
