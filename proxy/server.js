// Local AI proxy for ServiceHub (Lesson 09, Option 2).
// Start: npm start   (reads proxy/.env, which is git-ignored)
import http from 'node:http';
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { createHandler, geminiCaller } from './handler.js';

const { GEMINI_API_KEY, FIREBASE_PROJECT_ID, GEMINI_MODEL = 'gemini-3.8-flash', PORT = '8787' } =
  process.env;

if (!GEMINI_API_KEY || !FIREBASE_PROJECT_ID) {
  console.error('Missing GEMINI_API_KEY or FIREBASE_PROJECT_ID. Copy .env.example to .env and fill it in.');
  process.exit(1);
}

// Verifying ID tokens only needs the project ID (no service account).
initializeApp({ projectId: FIREBASE_PROJECT_ID });

const handler = createHandler({
  verifyToken: (token) => getAuth().verifyIdToken(token),
  callGemini: geminiCaller({ apiKey: GEMINI_API_KEY, model: GEMINI_MODEL }),
});

http
  .createServer((req, res) => {
    handler(req, res).catch((e) => {
      console.error(e);
      if (!res.headersSent) res.writeHead(500).end('{"error":"Proxy error"}');
    });
  })
  .listen(Number(PORT), '127.0.0.1', () => {
    console.log(`AI proxy on http://localhost:${PORT}/ask (model ${GEMINI_MODEL}, project ${FIREBASE_PROJECT_ID})`);
  });
