-- إعدادات عرض البانر وشكل شريط الإعلان الثابت
alter table public.store_settings
  add column if not exists banner_width integer not null default 100 check (banner_width between 50 and 100),
  add column if not exists promo_ticker_style text not null default '3d' check (promo_ticker_style in ('3d','rounded','flat','ribbon'));

update public.store_settings
set banner_width = coalesce(banner_width, 100),
    promo_ticker_style = coalesce(promo_ticker_style, '3d')
where id = 1;
