-- إعدادات البانر والصورة الإعلانية المتحركة بدل شريط الكتابة.
-- آمن للتشغيل أكثر من مرة، ولا يحذف أي بيانات للمتجر.
alter table public.store_settings
  add column if not exists banner_width integer not null default 100,
  add column if not exists banner_height integer not null default 230,
  add column if not exists promo_image_url text,
  add column if not exists promo_image_enabled boolean not null default true,
  add column if not exists promo_image_height integer not null default 130;

alter table public.store_settings drop constraint if exists store_settings_banner_height_check;
alter table public.store_settings add constraint store_settings_banner_height_check check (banner_height between 100 and 500);
alter table public.store_settings drop constraint if exists store_settings_banner_width_check;
alter table public.store_settings add constraint store_settings_banner_width_check check (banner_width between 50 and 100);
alter table public.store_settings drop constraint if exists store_settings_promo_image_height_check;
alter table public.store_settings add constraint store_settings_promo_image_height_check check (promo_image_height between 60 and 420);

-- إزالة قيود وأعمدة شريط الكتابة القديمة بعد استبداله بصورة إعلانية.
alter table public.store_settings drop constraint if exists store_settings_promo_ticker_speed_check;
alter table public.store_settings drop constraint if exists store_settings_promo_ticker_style_check;
alter table public.store_settings drop column if exists promo_ticker_enabled;
alter table public.store_settings drop column if exists promo_ticker_text;
alter table public.store_settings drop column if exists promo_ticker_bg;
alter table public.store_settings drop column if exists promo_ticker_speed;
alter table public.store_settings drop column if exists promo_ticker_style;

insert into public.store_settings (id) values (1) on conflict (id) do nothing;
update public.store_settings set
  banner_width = coalesce(banner_width, 100),
  banner_height = coalesce(banner_height, 230),
  promo_image_enabled = coalesce(promo_image_enabled, true),
  promo_image_height = coalesce(promo_image_height, 130)
where id = 1;

grant select on public.store_settings to anon, authenticated;
grant update on public.store_settings to authenticated;
notify pgrst, 'reload schema';
