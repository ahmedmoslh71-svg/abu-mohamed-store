// Register/update an Android FCM token. Protect this endpoint with Firebase App Check
// verification before production deployment.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response('Method not allowed', { status: 405 });
  const body = await req.json().catch(() => null);
  const token = body?.token;
  if (typeof token !== 'string' || token.length < 40 || token.length > 4096)
    return Response.json({ error: 'Invalid FCM token' }, { status: 400 });
  const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  const { error } = await db.from('push_devices').upsert({ fcm_token: token, platform: 'android', active: true, last_seen_at: new Date().toISOString() }, { onConflict: 'fcm_token' });
  if (error) return Response.json({ error: 'Could not register device' }, { status: 500 });
  return Response.json({ ok: true });
});
