const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'content-type',
  'Cache-Control': 'no-store',
  'Content-Type': 'application/json',
  'X-Content-Type-Options': 'nosniff',
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers });
}

Deno.serve(async (request: Request) => {
  if (request.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers });
  }
  if (request.method !== 'GET' && request.method !== 'POST') {
    return json({ error: 'Method not allowed' }, 405);
  }

  let email: unknown;
  if (request.method === 'GET') {
    email = new URL(request.url).searchParams.get('email');
  } else {
    // Bound streamed bodies rather than trusting Content-Length.
    const reader = request.body?.getReader();
    if (!reader) return json({ error: 'JSON body required' }, 400);
    const chunks: Uint8Array[] = [];
    let size = 0;
    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        size += value.byteLength;
        if (size > 2048) {
          await reader.cancel();
          return json({ error: 'Request too large' }, 413);
        }
        chunks.push(value);
      }
      const body = new Uint8Array(size);
      let offset = 0;
      for (const chunk of chunks) {
        body.set(chunk, offset);
        offset += chunk.byteLength;
      }
      email = JSON.parse(new TextDecoder().decode(body))?.email;
    } catch {
      return json({ error: 'Invalid JSON body' }, 400);
    } finally {
      reader.releaseLock();
    }
  }

  if (typeof email !== 'string') {
    return json({ error: 'A valid email is required' }, 400);
  }
  const normalizedEmail = email.trim().toLowerCase();
  if (normalizedEmail.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)) {
    return json({ error: 'A valid email is required' }, 400);
  }

  const url = Deno.env.get('SUPABASE_URL');
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !key) return json({ error: 'Service unavailable' }, 503);

  try {
    const response = await fetch(`${url}/rest/v1/rpc/lookup_premium_status`, {
      method: 'POST',
      headers: {
        apikey: key,
        Authorization: `Bearer ${key}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ lookup_email: normalizedEmail }),
      signal: AbortSignal.timeout(8000),
    });
    if (!response.ok) return json({ error: 'Service unavailable' }, 503);
    const premium: unknown = await response.json();
    if (typeof premium !== 'boolean') {
      return json({ error: 'Service unavailable' }, 503);
    }
    // Do not distinguish unknown accounts from non-premium accounts.
    return json({ is_premium: premium });
  } catch {
    return json({ error: 'Service unavailable' }, 503);
  }
});
