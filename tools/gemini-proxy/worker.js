// tools/gemini-proxy/worker.js
// Cloudflare Worker: keeps the Gemini API key on the server so it is never
// inside the app. The app posts a Gemini generateContent payload here.
//
// Deploy:
//   npm install -g wrangler
//   wrangler login
//   wrangler secret put GEMINI_API_KEY      (paste your key when asked)
//   wrangler deploy worker.js --name agricassist-gemini --compatibility-date 2026-11-01
//
// Build the app with:
//   --dart-define=GEMINI_PROXY_URL=https://agricassist-gemini.<you>.workers.dev
//
// Add a Cloudflare rate-limiting rule for this Worker in the dashboard so one
// device cannot use up the free quota for everyone.

const MAX_BODY_BYTES = 6_000_000; // photos are sent base64-encoded

export default {
  async fetch(request, env) {
    if (request.method !== 'POST') {
      return new Response('Method not allowed', { status: 405 });
    }
    const length = Number(request.headers.get('content-length') || 0);
    if (length > MAX_BODY_BYTES) {
      return new Response('Request too large', { status: 413 });
    }
    const model = env.GEMINI_MODEL || 'gemini-3.5-flash-lite';
    const url =
      'https://generativelanguage.googleapis.com/v1beta/models/' +
      model + ':generateContent';

    const upstream = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': env.GEMINI_API_KEY,
      },
      body: request.body,
    });

    return new Response(upstream.body, {
      status: upstream.status,
      headers: { 'Content-Type': 'application/json' },
    });
  },
};
