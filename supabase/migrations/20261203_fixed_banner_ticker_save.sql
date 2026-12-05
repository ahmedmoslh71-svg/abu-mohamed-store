-- إعدادات البانر والشريط الأساسي الثابت؛ يمكن تشغيل الملف أكثر من مرة بأمان.
alter table public.store_settings
  add column if not exists banner_width integer not null default 100,
  add column if not exists banner_height integer not null default 230,
  add column if not exists promo_ticker_enabled boolean not null default true,
  add column if not exists promo_ticker_text text not null default 'أهلاً بكم في متجر منظفات أبو محمد – نتمنى لكم تجربة تسوق ممتعة',
  add column if not exists promo_ticker_bg text not null default '#123d83',
  add column if not exists promo_ticker_speed integer not null default 22,
  add column if not exists promo_ticker_style text not null default '3d';

alter table public.store_settings drop constraint if exists store_settings_banner_height_check;
alter table public.store_settings add constraint store_settings_banner_height_check check (banner_height between 100 and 500);
alter table public.store_settings drop constraint if exists store_settings_banner_width_check;
alter table public.store_settings add constraint store_settings_banner_width_check check (banner_width between 50 and 100);
alter table public.store_settings drop constraint if exists store_settings_promo_ticker_speed_check;
alter table public.store_settings add constraint store_settings_promo_ticker_speed_check check (promo_ticker_speed between 8 and 60);
alter table public.store_settings drop constraint if exists store_settings_promo_ticker_style_check;
alter table public.store_settings add constraint store_settings_promo_ticker_style_check check (promo_ticker_style in ('3d','rounded','flat','ribbon'));

insert into public.store_settings (id) values (1) on conflict (id) do nothing;
update public.store_settings set
  banner_width=coalesce(banner_width,100), banner_height=coalesce(banner_height,230),
  promo_ticker_enabled=coalesce(promo_ticker_enabled,true),
  promo_ticker_text=coalesce(promo_ticker_text,'أهلاً بكم في متجر منظفات أبو محمد – نتمنى لكم تجربة تسوق ممتعة'),
  promo_ticker_bg=coalesce(promo_ticker_bg,'#123d83'), promo_ticker_speed=coalesce(promo_ticker_speed,22),
  promo_ticker_style=coalesce(promo_ticker_style,'3d') where id=1;

grant select on public.store_settings to anon, authenticated;
grant update on public.store_settings to authenticated;
notify pgrst, 'reload schema';
