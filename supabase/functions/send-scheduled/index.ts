// Supabase Edge Function: run every minute using Supabase Cron.
// Required secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY,
// FCM_SERVICE_ACCOUNT_JSON, CRON_SECRET.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { GoogleAuth } from 'https://esm.sh/google-auth-library@9';

const json = (body: unknown, status = 200) =>
  Response.json(body, { status });

Deno.serve(async (req) => {
  const expected = Deno.env.get('CRON_SECRET');
  if (!expected || req.headers.get('x-cron-secret') !== expected)
    return new Response('Unauthorized', { status: 401 });

  const url = Deno.env.get('SUPABASE_URL');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const raw = Deno.env.get('FCM_SERVICE_ACCOUNT_JSON');
  if (!url || !serviceKey || !raw) return json({ error: 'Missing server secrets' }, 503);

  let service: any;
  try { service = JSON.parse(raw); } catch { return json({ error: 'Invalid FCM service account JSON' }, 503); }
  if (!service.project_id) return json({ error: 'FCM project_id is missing' }, 503);

  const db = createClient(url, serviceKey);
  const auth = new GoogleAuth({ credentials: service, scopes: ['https://www.googleapis.com/auth/firebase.messaging'] });
  const client = await auth.getClient();
  const access = await client.getAccessToken();
  if (!access.token) return json({ error: 'Could not obtain Firebase access token' }, 502);

  const { data: devices, error: deviceError } = await db.from('push_devices')
    .select('id,fcm_token').eq('active', true);
  if (deviceError) return json({ error: 'Could not load devices' }, 500);
  if (!devices?.length) return json({ processed: 0, sent: 0, failed: 0, message: 'No registered devices' });

  async function send(title: string, body: string) {
    let success = 0, failure = 0;
    for (const device of devices) {
      const response = await fetch(`https://fcm.googleapis.com/v1/projects/${service.project_id}/messages:send`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${access.token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({ message: { token: device.fcm_token, notification: { title, body } } })
      });
      if (response.ok) success++;
      else {
        failure++;
        // FCM UNREGISTERED / invalid token: deactivate it.
        const detail = await response.text();
        if (response.status === 404 || (response.status === 400 && /UNREGISTERED|INVALID_ARGUMENT/.test(detail)))
          await db.from('push_devices').update({ active: false }).eq('id', device.id);
      }
    }
    return { success, failure };
  }

  let sent = 0, failed = 0, processed = 0;
  const now = new Date();
  const cairoParts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Africa/Cairo', year: 'numeric', month: '2-digit', day: '2-digit',
    hour: '2-digit', minute: '2-digit', hourCycle: 'h23'
  }).formatToParts(now);
  const part = (type: string) => cairoParts.find(p => p.type === type)?.value ?? '';
  const cairoDate = `${part('year')}-${part('month')}-${part('day')}`;
  const cairoTime = `${part('hour')}:${part('minute')}:00`;

  // Atomically claim today's daily message so multiple Cron invocations cannot duplicate it.
  const { data: daily, error: dailyError } = await db.from('notification_settings')
    .update({ daily_last_claimed_date: cairoDate, updated_at: now.toISOString() })
    .eq('id', 1).eq('daily_enabled', true).lte('daily_time', cairoTime)
    .or(`daily_last_claimed_date.is.null,daily_last_claimed_date.neq.${cairoDate}`)
    .select('daily_title,daily_body').maybeSingle();
  if (dailyError) return json({ error: 'Could not claim daily notification' }, 500);

  if (daily?.daily_title && daily?.daily_body) {
    processed++;
    const result = await send(daily.daily_title, daily.daily_body);
    if (result.success) sent++;
    else {
      failed++;
      // Permit retry later today if all device sends failed.
      await db.from('notification_settings').update({ daily_last_claimed_date: null }).eq('id', 1).eq('daily_last_claimed_date', cairoDate);
    }
  }

  const { data: notices, error } = await db.from('notifications')
    .select('id,title,body,scheduled_at')
    .eq('status', 'pending')
    .or(`scheduled_at.is.null,scheduled_at.lte.${now.toISOString()}`)
    .order('created_at', { ascending: true }).limit(30);
  if (error) return json({ error: 'Could not load scheduled notifications', sent, failed }, 500);

  for (const notice of notices ?? []) {
    processed++;
    const result = await send(notice.title, notice.body);
    const status = result.success > 0 ? 'sent' : 'failed';
    const { error: updateError } = await db.from('notifications').update({
      status,
      sent_at: status === 'sent' ? new Date().toISOString() : null,
      error_message: status === 'failed' ? `Failed for ${result.failure} registered device(s)` : null
    }).eq('id', notice.id).eq('status', 'pending');
    if (!updateError && status === 'sent') sent++;
    else failed++;
  }

  return json({ processed, sent, failed, daily_due: !!daily });
});
