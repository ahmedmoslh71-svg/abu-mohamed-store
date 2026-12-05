-- Additional owner controls for layout, visibility and customer-facing labels.
alter table public.store_settings
  add column if not exists banner_height integer not null default 230 check (banner_height between 100 and 500),
  add column if not exists product_image_height integer not null default 130 check (product_image_height between 70 and 320),
  add column if not exists category_image_height integer not null default 145 check (category_image_height between 70 and 320),
  add column if not exists subcategory_image_height integer not null default 105 check (subcategory_image_height between 60 and 260),
  add column if not exists card_radius integer not null default 18 check (card_radius between 0 and 40),
  add column if not exists grid_gap integer not null default 13 check (grid_gap between 4 and 32),
  add column if not exists show_search boolean not null default true,
  add column if not exists show_cart_button boolean not null default true,
  add column if not exists show_contact_button boolean not null default true,
  add column if not exists show_share_button boolean not null default true,
  add column if not exists show_admin_button boolean not null default false,
  add column if not exists categories_heading text not null default 'أقسام المتجر',
  add column if not exists cart_button_label text not null default 'السلة وإتمام الطلب',
  add column if not exists contact_button_label text not null default 'تواصل على الواتس',
  add column if not exists share_button_label text not null default 'مشاركة التطبيق',
  add column if not exists admin_button_label text not null default 'لوحة التحكم';
notify pgrst, 'reload schema';
