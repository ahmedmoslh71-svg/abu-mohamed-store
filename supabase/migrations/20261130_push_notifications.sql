-- Push notification device registry and scheduled notification metadata.
create table if not exists public.push_devices (
  id uuid primary key default gen_random_uuid(),
  fcm_token text not null unique,
  platform text not null default 'android' check (platform in ('android')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);
alter table public.notifications add column if not exists sent_at timestamptz;
alter table public.notifications add column if not exists error_message text;
alter table public.notifications add column if not exists status text not null default 'pending';
create index if not exists notifications_pending_schedule_idx on public.notifications (scheduled_at) where status = 'pending';
alter table public.push_devices enable row level security;
revoke all on public.push_devices from anon, authenticated;
