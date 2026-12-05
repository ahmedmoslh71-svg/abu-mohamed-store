-- Run once in Supabase SQL Editor after replacing 71beec2b-888a-4a5f-916b-a7796d8c03f0 with the store owner's Auth user UUID.
create table if not exists public.notification_settings (
  id integer primary key check (id = 1),
  daily_enabled boolean not null default false,
  daily_title text not null default '',
  daily_body text not null default '',
  daily_time time not null default '18:00',
  daily_last_claimed_date date,
  updated_at timestamptz not null default now()
);
alter table public.notification_settings enable row level security;
drop policy if exists "Store owner manages notification settings" on public.notification_settings;
create policy "Store owner manages notification settings"
  on public.notification_settings for all to authenticated
  using (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid)
  with check (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid);
grant select, insert, update on public.notification_settings to authenticated;
insert into public.notification_settings (id) values (1) on conflict (id) do nothing;

-- Keep device tokens inaccessible to browser clients; Edge Functions use service_role.
alter table public.push_devices enable row level security;
revoke all on public.push_devices from anon, authenticated;
