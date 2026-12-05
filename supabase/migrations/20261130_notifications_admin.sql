-- جدول إشعارات متجر منظفات أبو محمد
-- استبدل 71beec2b-888a-4a5f-916b-a7796d8c03f0 بنفس UUID صاحب المتجر المستخدم في سياسات قاعدة البيانات الحالية.
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 1 and 100),
  body text not null check (char_length(body) between 1 and 500),
  scheduled_at timestamptz,
  status text not null default 'pending' check (status in ('pending','sent','failed')),
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  error_message text
);
create index if not exists notifications_schedule_idx
  on public.notifications(status, scheduled_at);
alter table public.notifications enable row level security;
drop policy if exists "Store owner manages notifications" on public.notifications;
create policy "Store owner manages notifications"
  on public.notifications for all to authenticated
  using (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid)
  with check (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid);
