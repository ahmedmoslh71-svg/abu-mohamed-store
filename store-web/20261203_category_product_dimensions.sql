-- إعدادات أبعاد بطاقات الأقسام والمنتجات الخاصة بموقع المتجر فقط
ALTER TABLE public.store_settings
  ADD COLUMN IF NOT EXISTS category_card_width integer NOT NULL DEFAULT 100,
  ADD COLUMN IF NOT EXISTS subcategory_card_width integer NOT NULL DEFAULT 100,
  ADD COLUMN IF NOT EXISTS product_card_width integer NOT NULL DEFAULT 48;

ALTER TABLE public.store_settings
  DROP CONSTRAINT IF EXISTS store_settings_category_card_width_check,
  DROP CONSTRAINT IF EXISTS store_settings_subcategory_card_width_check,
  DROP CONSTRAINT IF EXISTS store_settings_product_card_width_check;

ALTER TABLE public.store_settings
  ADD CONSTRAINT store_settings_category_card_width_check CHECK (category_card_width BETWEEN 25 AND 100),
  ADD CONSTRAINT store_settings_subcategory_card_width_check CHECK (subcategory_card_width BETWEEN 25 AND 100),
  ADD CONSTRAINT store_settings_product_card_width_check CHECK (product_card_width BETWEEN 25 AND 100);

-- إعدادات التطبيق محفوظة في app_settings.settings كـ JSONB؛ لا تحتاج أعمدة إضافية.
