import { test } from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { createHandler, geminiCaller } from './handler.js';

const verifyToken = async (t) => {
  if (t !== 'good-token') throw new Error('bad token');
  return { uid: 'u1' };
};

async function withServer(options, fn) {
  const server = http.createServer(createHandler({ verifyToken, ...options }));
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const url = `http://127.0.0.1:${server.address().port}`;
  try {
    await fn(url);
  } finally {
    server.close();
  }
}

const ask = (url, { token = 'good-token', body = { prompt: 'Hi' }, origin } = {}) =>
  fetch(`${url}/ask`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
      ...(origin ? { Origin: origin } : {}),
    },
    body: typeof body === 'string' ? body : JSON.stringify(body),
  });

test('valid token and prompt returns the Gemini answer', async () => {
  let seen;
  await withServer({ callGemini: async (p) => ((seen = p), 'Hello!') }, async (url) => {
    const r = await ask(url, { body: { prompt: '  Hi  ' } });
    assert.equal(r.status, 200);
    assert.deepEqual(await r.json(), { text: 'Hello!' });
    assert.equal(seen, 'Hi');
  });
});

test('missing or bad token is rejected before Gemini is called', async () => {
  let called = false;
  await withServer({ callGemini: async () => ((called = true), 'x') }, async (url) => {
    const r = await ask(url, { token: 'forged' });
    assert.equal(r.status, 401);
    assert.equal(called, false);
  });
});

test('bad bodies and prompts get 400', async () => {
  await withServer({ callGemini: async () => 'x' }, async (url) => {
    assert.equal((await ask(url, { body: 'not json' })).status, 400);
    assert.equal((await ask(url, { body: { prompt: '   ' } })).status, 400);
    assert.equal((await ask(url, { body: { prompt: 'a'.repeat(4001) } })).status, 400);
    assert.equal((await ask(url, { body: { prompt: 42 } })).status, 400);
  });
});

test('per-user rate limit returns 429 with a retry hint', async () => {
  await withServer({ callGemini: async () => 'x', perMinute: 2 }, async (url) => {
    assert.equal((await ask(url)).status, 200);
    assert.equal((await ask(url)).status, 200);
    const r = await ask(url);
    assert.equal(r.status, 429);
    assert.match((await r.json()).error, /retry in 60s/);
  });
});

test('Gemini errors pass through with their status', async () => {
  const callGemini = async () => {
    const e = new Error('503 UNAVAILABLE This model is experiencing high demand');
    e.status = 503;
    throw e;
  };
  await withServer({ callGemini }, async (url) => {
    const r = await ask(url);
    assert.equal(r.status, 503);
    assert.match((await r.json()).error, /high demand/);
  });
});

test('CORS only for localhost origins; unknown paths 404', async () => {
  await withServer({ callGemini: async () => 'x' }, async (url) => {
    const ok = await ask(url, { origin: 'http://localhost:8090' });
    assert.equal(ok.headers.get('access-control-allow-origin'), 'http://localhost:8090');
    const evil = await ask(url, { origin: 'https://evil.example' });
    assert.equal(evil.headers.get('access-control-allow-origin'), null);
    const pre = await fetch(`${url}/ask`, { method: 'OPTIONS', headers: { Origin: 'http://localhost:8090' } });
    assert.equal(pre.status, 204);
    assert.equal((await fetch(`${url}/other`, { method: 'POST' })).status, 404);
  });
});

test('geminiCaller sends the key in a header and reads the answer', async () => {
  let req;
  const fetchImpl = async (u, init) => {
    req = { u, init };
    return new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: 'A' }, { text: 'B' }] } }] }));
  };
  const text = await geminiCaller({ apiKey: 'k', model: 'm', fetchImpl })('Hi');
  assert.equal(text, 'AB');
  assert.match(req.u, /models\/m:generateContent$/);
  assert.equal(req.init.headers['x-goog-api-key'], 'k');
  assert.ok(!req.u.includes('k='), 'key must not be in the URL');
});

test('geminiCaller keeps status and retry hint on 429', async () => {
  const fetchImpl = async () =>
    new Response(
      JSON.stringify({ error: { status: 'RESOURCE_EXHAUSTED', message: 'Please retry in 23.9s.' } }),
      { status: 429 },
    );
  await assert.rejects(geminiCaller({ apiKey: 'k', model: 'm', fetchImpl })('Hi'), (e) => {
    assert.equal(e.status, 429);
    assert.match(e.message, /429 RESOURCE_EXHAUSTED Please retry in 23\.9s\./);
    return true;
  });
});
