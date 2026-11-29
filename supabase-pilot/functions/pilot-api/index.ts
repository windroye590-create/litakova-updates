// The application already uses a challenge/proof + opaque-session protocol.
// verify_jwt=false is intentional: every authenticated method checks its token
// inside the private transaction router. No privileged key reaches the client.
const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'content-type, apikey', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };
const response = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' },
});
const apiUrl = Deno.env.get('SUPABASE_URL');
const keys = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') || '{}');
const serverKey = keys.default || Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
// Match the native host's bounded body limit, including 200 long UTF-8 questions.
const maxBodyBytes = 8 * 1024 * 1024;

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return response({ ok: false, code: 'BAD_METHOD' }, 405);
  if (!apiUrl || !serverKey) return response({ ok: false, code: 'CONFIGURATION' }, 503);
  const requestId = crypto.randomUUID();
  let parsed = false;
  try {
    const reader = req.body?.getReader();
    if (!reader) return response({ ok: false, code: 'BAD_REQUEST' }, 400);
    const parts: Uint8Array[] = []; let size = 0;
    for (;;) {
      const { done, value } = await reader.read(); if (done) break;
      size += value.byteLength;
      if (size > maxBodyBytes) { await reader.cancel(); return response({ ok: false, code: 'BODY_TOO_LARGE' }, 413); }
      parts.push(value);
    }
    const bytes = new Uint8Array(size); let at = 0;
    for (const part of parts) { bytes.set(part, at); at += part.byteLength; }
    const request = JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(bytes));
    if (!request || typeof request !== 'object' || Array.isArray(request)) return response({ ok: false, code: 'BAD_REQUEST' }, 400);
    parsed = true;
    const started = performance.now();
    const headers: Record<string, string> = { 'Content-Type': 'application/json', apikey: serverKey };
    if (!serverKey.startsWith('sb_secret_')) headers.Authorization = `Bearer ${serverKey}`;
    const result = await fetch(`${apiUrl}/rest/v1/rpc/litakova_pilot_api`, {
      method: 'POST', headers, body: JSON.stringify({ request }), signal: AbortSignal.timeout(20_000),
    });
    if (!result.ok) {
      // Keep database diagnostics server-side, without logging request bodies,
      // tokens, password proofs, or key material.
      const failure = await result.json().catch(() => ({}));
      console.error(JSON.stringify({ requestId, status: result.status, code: failure.code }));
      return response({ ok: false, code: 'SERVER_ERROR', error: 'Сервер тимчасово недоступний.', requestId }, 503);
    }
    const value = await result.json();
    if (request.action === 'local-storage-authorize') return response(value);
    return response({ ...value, pilot: true, serverMs: Math.round(performance.now() - started) });
  } catch (error) {
    if (!parsed && (error instanceof SyntaxError || error instanceof TypeError)) return response({ ok: false, code: 'BAD_REQUEST' }, 400);
    console.error(JSON.stringify({ requestId, error: error instanceof Error ? error.name : 'Unknown' }));
    return response({ ok: false, code: 'TIMEOUT', error: 'Повторіть запит; локальні відповіді збережено.', requestId }, 503);
  }
});
