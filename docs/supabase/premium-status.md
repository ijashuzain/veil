# Public premium status lookup

Endpoint: `https://verlsbmdqggejpfmvzue.supabase.co/functions/v1/premium-status`

No API key or sign-in is required. GET accepts a URL-encoded `email` query parameter. POST accepts JSON `{ "email": "person@example.com" }` and is preferred because emails in query strings can appear in browser history and access logs.

```sh
curl -X POST 'https://verlsbmdqggejpfmvzue.supabase.co/functions/v1/premium-status' \
  -H 'Content-Type: application/json' \
  -d '{"email":"person@example.com"}'
```

Success: HTTP 200 with `{ "is_premium": true }` or `{ "is_premium": false }`.
Unknown emails, deleted accounts, and missing profiles return false without exposing account existence. Matching ignores case and surrounding whitespace. Only `user_profiles.is_premium = true` for a non-deleted account returns true.

Invalid input returns HTTP 400. Unsupported methods return 405. POST bodies over 2048 bytes return 413. Backend failures return 503, not a misleading false. Responses use `Cache-Control: no-store`.

## Privacy and authorization

This is deliberately public: anyone can query whether a supplied email has premium status. It does not prove the caller owns that email and must never grant playback, account access, or payment privileges. No application-level rate limiter is included. Add gateway rate limiting or authenticated access if abuse or privacy requirements demand it. CORS is not access control.

The SQL helper joins `auth.users` to `public.user_profiles` and is executable only by `service_role`. The Edge Function holds the service key server-side, returns only a boolean, and does not log submitted emails. Existing table RLS policies are unchanged.

## Deploy

```sh
supabase db push --linked
supabase functions deploy premium-status --project-ref verlsbmdqggejpfmvzue
```

JWT verification is explicitly disabled only for this function in `supabase/config.toml`. The function uses the Supabase-provided `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` environment variables.
