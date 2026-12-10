const { Readable, Transform } = require('node:stream');
const { pipeline } = require('node:stream/promises');

const RECITERS = new Set(['ar.alafasy', 'ar.abdurrahmaansudais']);
const BITRATES = new Set(['32', '40', '48', '64', '128', '192']);
const MAX_BYTES = 16 * 1024 * 1024;

module.exports = async function handler(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, HEAD, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Range');
  res.setHeader('Access-Control-Expose-Headers', 'Accept-Ranges, Content-Length, Content-Range');
  res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');

  if (req.method === 'OPTIONS') {
    res.statusCode = 204;
    return res.end();
  }
  if (!['GET', 'HEAD'].includes(req.method)) {
    res.setHeader('Allow', 'GET, HEAD, OPTIONS');
    res.statusCode = 405;
    return res.end('Method not allowed');
  }

  const parts = Array.isArray(req.query.path)
    ? req.query.path
    : String(req.query.path || '').split('/');
  if (
    parts.length !== 3 ||
    !BITRATES.has(parts[0]) ||
    !RECITERS.has(parts[1]) ||
    !/^(?:[1-9]\\d{0,3}|[1-5]\\d{3}|6[0-1]\\d{2}|62[0-2]\\d|623[0-6])\\.mp3$/.test(parts[2])
  ) {
    res.statusCode = 400;
    return res.end('Invalid audio path');
  }

  const range = req.headers.range;
  if (range && !/^bytes=\\d*-\\d*$/.test(range)) {
    res.statusCode = 416;
    return res.end('Invalid range');
  }

  try {
    const upstreamUrl = 'https://cdn.islamic.network/quran/audio/' + parts.join('/');
    const headers = {};
    if (range) headers.Range = range;
    const upstream = await fetch(upstreamUrl, {
      method: req.method,
      headers,
      redirect: 'error',
      signal: AbortSignal.timeout(20000),
    });

    if (![200, 206, 416].includes(upstream.status)) {
      res.statusCode = upstream.status === 404 ? 404 : 502;
      return res.end('Audio source unavailable');
    }

    const length = Number(upstream.headers.get('content-length') || 0);
    if (length > MAX_BYTES) {
      await upstream.body?.cancel();
      res.statusCode = 413;
      return res.end('Audio file too large');
    }

    res.statusCode = upstream.status;
    res.setHeader('Content-Type', 'audio/mpeg');
    res.setHeader('Cache-Control', 'public, max-age=86400, stale-while-revalidate=604800');
    res.setHeader('Accept-Ranges', 'bytes');
    for (const name of ['content-length', 'content-range']) {
      const value = upstream.headers.get(name);
      if (value) res.setHeader(name, value);
    }

    if (req.method === 'HEAD' || upstream.status === 416 || !upstream.body) {
      return res.end();
    }

    let received = 0;
    const limiter = new Transform({
      transform(chunk, encoding, callback) {
        received += chunk.length;
        if (received > MAX_BYTES) {
          callback(new Error('Audio response exceeds size limit'));
        } else {
          callback(null, chunk);
        }
      },
    });
    await pipeline(Readable.fromWeb(upstream.body), limiter, res);
  } catch (_) {
    if (!res.headersSent) {
      res.statusCode = 502;
      res.end('Audio proxy failed');
    } else {
      res.destroy();
    }
  }
};
