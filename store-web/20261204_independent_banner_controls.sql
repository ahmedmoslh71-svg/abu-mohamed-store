-- إعدادات مستقلة وكاملة لأبعاد وطريقة عرض البنر والصورة المتحركة في الموقع والتطبيق.
-- لا يحذف أو يستبدل أي إعدادات موجودة.
alter table public.store_settings
  add column if not exists banner_fit text not null default 'cover',
  add column if not exists banner_position_x integer not null default 50,
  add column if not exists banner_position_y integer not null default 50,
  add column if not exists banner_radius integer not null default 0,
  add column if not exists promo_image_fit text not null default 'cover',
  add column if not exists promo_position_x integer not null default 50,
  add column if not exists promo_position_y integer not null default 50,
  add column if not exists promo_radius integer not null default 0;

update public.store_settings set
  banner_fit = coalesce(banner_fit, 'cover'),
  banner_position_x = coalesce(banner_position_x, 50),
  banner_position_y = coalesce(banner_position_y, 50),
  banner_radius = coalesce(banner_radius, 0),
  promo_image_fit = coalesce(promo_image_fit, 'cover'),
  promo_position_x = coalesce(promo_position_x, 50),
  promo_position_y = coalesce(promo_position_y, 50),
  promo_radius = coalesce(promo_radius, 0)
where id = 1;

-- ضمان وجود سجل التطبيق حتى لو لم يُنشأ في ترحيل سابق أو تم حذفه.
insert into public.app_settings (id, settings)
values (1, '{}'::jsonb)
on conflict (id) do nothing;

-- التطبيق يخزن كل مفاتيح العرض داخل app_settings.settings (JSONB) المستقل.
update public.app_settings
set settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object(
  'banner_width', coalesce((settings->>'banner_width')::integer, 100),
  'banner_position_x', coalesce((settings->>'banner_position_x')::integer, 50),
  'banner_position_y', coalesce((settings->>'banner_position_y')::integer, 50),
  'banner_radius', coalesce((settings->>'banner_radius')::integer, 0),
  'promo_image_fit', coalesce(settings->>'promo_image_fit', 'cover'),
  'promo_image_width', coalesce((settings->>'promo_image_width')::integer, 100),
  'promo_position_x', coalesce((settings->>'promo_position_x')::integer, 50),
  'promo_position_y', coalesce((settings->>'promo_position_y')::integer, 50),
  'promo_radius', coalesce((settings->>'promo_radius')::integer, 0)
), updated_at = now()
where id = 1;

notify pgrst, 'reload schema';
