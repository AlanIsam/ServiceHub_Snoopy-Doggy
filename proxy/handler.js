// POST /ask {"prompt": "..."} with "Authorization: Bearer <Firebase ID token>"
// -> 200 {"text": "..."} or an error status with {"error": "..."}.
// verifyToken and callGemini are passed in so tests can fake them.

const MAX_PROMPT = 4000;
const MAX_BODY = 16 * 1024;

export function createHandler({
  verifyToken,
  callGemini,
  allowedOrigin = /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/,
  perMinute = 10,
  now = () => Date.now(),
}) {
  // shortcut: in-memory per-user limit, resets on restart; use a shared store if hosted with several instances.
  const recent = new Map();

  function limited(uid) {
    const t = now();
    const hits = (recent.get(uid) ?? []).filter((x) => t - x < 60_000);
    if (hits.length >= perMinute) return true;
    hits.push(t);
    recent.set(uid, hits);
    return false;
  }

  return async function handle(req, res) {
    const origin = req.headers.origin;
    if (origin && allowedOrigin.test(origin)) {
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
      res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
      res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
    }
    const send = (status, body) => {
      res.writeHead(status, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify(body));
    };

    if (req.method === 'OPTIONS') return send(204, {});
    if (req.method !== 'POST' || req.url !== '/ask') {
      return send(404, { error: 'Not found' });
    }

    const token = (req.headers.authorization ?? '').replace(/^Bearer /, '');
    let uid;
    try {
      uid = (await verifyToken(token)).uid;
    } catch {
      return send(401, { error: 'Please log in again.' });
    }
    if (limited(uid)) {
      return send(429, { error: 'Too many requests. Please retry in 60s.' });
    }

    let prompt;
    try {
      const raw = await readBody(req);
      prompt = JSON.parse(raw).prompt;
    } catch {
      return send(400, { error: 'Body must be JSON: {"prompt": "..."}' });
    }
    if (typeof prompt !== 'string' || !prompt.trim() || prompt.length > MAX_PROMPT) {
      return send(400, { error: `Prompt must be 1-${MAX_PROMPT} characters.` });
    }

    try {
      return send(200, { text: await callGemini(prompt.trim()) });
    } catch (e) {
      // Pass Gemini's status and message through so the app can retry 429/503.
      return send(e.status ?? 502, { error: e.message ?? 'AI request failed.' });
    }
  };
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    req.on('data', (c) => {
      size += c.length;
      if (size > MAX_BODY) {
        reject(new Error('too large'));
        req.destroy();
      } else {
        chunks.push(c);
      }
    });
    req.on('end', () => resolve(Buffer.concat(chunks).toString('utf8')));
    req.on('error', reject);
  });
}

/// Real Gemini call with the server-side key (never sent to the app).
export function geminiCaller({ apiKey, model, fetchImpl = fetch }) {
  return async (prompt) => {
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`;
    const r = await fetchImpl(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
      body: JSON.stringify({ contents: [{ parts: [{ text: prompt }] }] }),
    });
    const body = await r.json().catch(() => ({}));
    if (!r.ok) {
      const err = new Error(`${r.status} ${body.error?.status ?? ''} ${body.error?.message ?? ''}`.trim());
      err.status = r.status;
      throw err;
    }
    const text = (body.candidates?.[0]?.content?.parts ?? [])
      .map((p) => p.text ?? '')
      .join('')
      .trim();
    if (!text) {
      const err = new Error('No answer returned.');
      err.status = 502;
      throw err;
    }
    return text;
  };
}
