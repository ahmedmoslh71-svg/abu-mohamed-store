-- فصل إعدادات تطبيق أندرويد عن إعدادات موقع المتجر.
-- يحتفظ store_settings بإعدادات الموقع الحالية، ويضيف app_settings مستقلاً للتطبيق.
create table if not exists public.app_settings (
  id integer primary key check (id = 1),
  settings jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
insert into public.app_settings (id, settings)
values (1, jsonb_build_object(
  'banner_height', 220,
  'banner_fit', 'cover',
  'promo_image_height', 150,
  'promo_image_enabled', true,
  'primary_color', '#123d83',
  'secondary_color', '#079b39',
  'background_color', '#f2f7ff',
  'grid_gap', 10,
  'card_radius', 14,
  'category_image_height', 120,
  'categories_one_column', true
)) on conflict (id) do nothing;
alter table public.app_settings enable row level security;
grant select on public.app_settings to anon, authenticated;
grant insert, update on public.app_settings to authenticated;
drop policy if exists "Public can read app settings" on public.app_settings;
create policy "Public can read app settings" on public.app_settings
  for select to anon, authenticated using (true);
drop policy if exists "Store owner manages app settings" on public.app_settings;
create policy "Store owner manages app settings" on public.app_settings
  for all to authenticated using (public.store_is_owner())
  with check (public.store_is_owner());
notify pgrst, 'reload schema';
