-- تكبير مساحة الصورة الإعلانية المتحركة إلى ارتفاع أوضح.
-- آمن للتشغيل أكثر من مرة، ولا يحذف أي بيانات.
alter table public.store_settings
  alter column promo_image_height set default 260;

alter table public.store_settings
  drop constraint if exists store_settings_promo_image_height_check;
alter table public.store_settings
  add constraint store_settings_promo_image_height_check
  check (promo_image_height between 120 and 600);

-- إذا كان المتجر يستخدم القيمة الافتراضية القديمة (130px أو أقل)، ارفعها إلى 260px.
update public.store_settings
set promo_image_height = 260
where id = 1 and coalesce(promo_image_height, 130) <= 130;

notify pgrst, 'reload schema';
