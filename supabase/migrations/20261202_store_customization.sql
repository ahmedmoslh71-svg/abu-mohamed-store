-- Owner-managed live store branding and application download settings.
create table if not exists public.store_settings (
  id integer primary key check (id = 1),
  store_name text not null default 'منظفات أبو محمد',
  location_text text not null default 'السلمانية',
  contact_phone text not null default '01016980935',
  whatsapp_phone text not null default '201016980935',
  description text not null default '',
  banner_url text,
  logo_url text,
  primary_color text not null default '#123d83',
  secondary_color text not null default '#079b39',
  background_color text not null default '#f2f7ff',
  font_family text not null default 'Tahoma,Arial,sans-serif',
  app_download_enabled boolean not null default false,
  app_download_label text not null default 'تحميل التطبيق',
  app_download_url text,
  updated_at timestamptz not null default now()
);
insert into public.store_settings (id) values (1) on conflict (id) do nothing;
alter table public.store_settings enable row level security;
grant select on public.store_settings to anon, authenticated;
grant insert, update on public.store_settings to authenticated;
drop policy if exists "Public can read store settings" on public.store_settings;
create policy "Public can read store settings" on public.store_settings
  for select to anon, authenticated using (true);
drop policy if exists "Store owner manages store settings" on public.store_settings;
create policy "Store owner manages store settings" on public.store_settings
  for all to authenticated
  using (public.store_is_owner())
  with check (public.store_is_owner());
notify pgrst, 'reload schema';
