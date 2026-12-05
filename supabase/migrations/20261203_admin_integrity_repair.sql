-- منظفات أبو محمد: إصلاح تكاملي لإعدادات لوحة التحكم والصلاحيات والتخزين.
-- شغّل بعد جميع migrations حتى 20261202، وبشكل خاص staff_permissions و order_form_templates.
-- آمن لإعادة التشغيل ولا يحذف بيانات المتجر أو الطلبات أو المنتجات.

-- 1) أعمدة شريط الرسالة المتحركة التي كانت غير مضافة إلى migration الأساسية.
alter table public.store_settings
  add column if not exists promo_ticker_enabled boolean not null default true,
  add column if not exists promo_ticker_text text not null default 'أهلاً بكم في متجر منظفات أبو محمد – نتمنى لكم تجربة تسوق ممتعة',
  add column if not exists promo_ticker_bg text not null default '#123d83',
  add column if not exists promo_ticker_speed integer not null default 22;

update public.store_settings
set promo_ticker_enabled = coalesce(promo_ticker_enabled, true),
    promo_ticker_text = coalesce(promo_ticker_text, 'أهلاً بكم في متجر منظفات أبو محمد – نتمنى لكم تجربة تسوق ممتعة'),
    promo_ticker_bg = coalesce(promo_ticker_bg, '#123d83'),
    promo_ticker_speed = coalesce(promo_ticker_speed, 22)
where id = 1;

-- 2) ضمان وجود سجل إعدادات المتجر.
insert into public.store_settings (id) values (1) on conflict (id) do nothing;

-- 3) إصلاح دالة الصلاحيات حتى لا تتعطل بسبب قيمة JSON غير متوقعة.
create or replace function public.has_store_permission(permission_key text)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select public.store_is_owner() or exists (
    select 1 from public.store_staff s
    where s.user_id = (select auth.uid())
      and s.is_active = true
      and (s.permissions ->> permission_key) = 'true'
  );
$$;
revoke all on function public.has_store_permission(text) from public;
grant execute on function public.has_store_permission(text) to authenticated;

-- 4) توحيد سياسة إعدادات المتجر: قراءة عامة، وتعديل للمالك فقط.
alter table public.store_settings enable row level security;
grant select on public.store_settings to anon, authenticated;
grant insert, update on public.store_settings to authenticated;
drop policy if exists "Public can read store settings" on public.store_settings;
create policy "Public can read store settings" on public.store_settings
  for select to anon, authenticated using (true);
drop policy if exists "Store owner manages store settings" on public.store_settings;
create policy "Store owner manages store settings" on public.store_settings
  for all to authenticated
  using (public.store_is_owner()) with check (public.store_is_owner());

-- 5) إزالة سياسات الكتابة القديمة المعروفة/غير المعروفة التي قد تتجاوز صلاحيات الإداريين.
-- نحتفظ بسياسات القراءة العامة في الأقسام والمنتجات، وبسياسة إرسال الطلبات من العملاء.
do $$
declare p record;
begin
  for p in
    select schemaname, tablename, policyname
    from pg_policies
    where schemaname = 'public'
      and (
        (tablename in ('categories','products') and cmd in ('ALL','INSERT','UPDATE','DELETE')
          and policyname not in ('Authorized staff manage categories','Authorized staff manage products'))
        or (tablename = 'subcategories' and cmd in ('ALL','INSERT','UPDATE','DELETE')
          and policyname <> 'Authorized staff manage subcategories')
        or (tablename = 'notifications' and policyname <> 'Authorized staff manage notifications')
        or (tablename = 'notification_settings' and policyname <> 'Authorized staff manage notification settings')
        or (tablename = 'orders' and policyname not in ('Customers can submit orders','Authorized staff read orders','Authorized staff update orders'))
        or (tablename = 'store_settings' and policyname not in ('Public can read store settings','Store owner manages store settings'))
        or (tablename = 'order_form_settings' and policyname not in ('Public can read order form labels','Store owner manages order form labels'))
        or (tablename = 'order_form_templates' and policyname not in ('Public reads active order form template','Owner manages order form templates'))
      )
  loop
    execute format('drop policy if exists %I on %I.%I', p.policyname, p.schemaname, p.tablename);
  end loop;
end $$;

-- 6) إعادة إنشاء سياسات الإدارة الدقيقة بعد إزالة أي سياسات كتابة قديمة.
drop policy if exists "Authorized staff manage categories" on public.categories;
create policy "Authorized staff manage categories" on public.categories
  for all to authenticated using (public.has_store_permission('categories'))
  with check (public.has_store_permission('categories'));
drop policy if exists "Authorized staff manage products" on public.products;
create policy "Authorized staff manage products" on public.products
  for all to authenticated using (public.has_store_permission('products'))
  with check (public.has_store_permission('products'));
drop policy if exists "Authorized staff manage subcategories" on public.subcategories;
create policy "Authorized staff manage subcategories" on public.subcategories
  for all to authenticated using (public.has_store_permission('categories'))
  with check (public.has_store_permission('categories'));
drop policy if exists "Authorized staff manage notifications" on public.notifications;
create policy "Authorized staff manage notifications" on public.notifications
  for all to authenticated using (public.has_store_permission('notifications'))
  with check (public.has_store_permission('notifications'));
drop policy if exists "Authorized staff manage notification settings" on public.notification_settings;
create policy "Authorized staff manage notification settings" on public.notification_settings
  for all to authenticated using (public.has_store_permission('notifications'))
  with check (public.has_store_permission('notifications'));
drop policy if exists "Authorized staff read orders" on public.orders;
create policy "Authorized staff read orders" on public.orders
  for select to authenticated using (public.has_store_permission('orders'));
drop policy if exists "Authorized staff update orders" on public.orders;
create policy "Authorized staff update orders" on public.orders
  for update to authenticated using (public.has_store_permission('orders'))
  with check (public.has_store_permission('orders'));

-- 7) تأكيد وجود bucket صور المتجر وإتاحته للعرض العام (الصور المعروضة للعملاء عامة بطبيعتها).
insert into storage.buckets (id, name, public)
values ('store-images', 'store-images', true)
on conflict (id) do update set public = true;

-- إصلاح صلاحيات التخزين حسب مجلد الصورة: المنتجات/الأقسام/الهوية التجارية.
drop policy if exists "Admin deletes store images" on storage.objects;
drop policy if exists "Admin updates store images" on storage.objects;
drop policy if exists "Admin uploads store images" on storage.objects;
drop policy if exists "Authorized staff upload store images" on storage.objects;
drop policy if exists "Authorized staff update store images" on storage.objects;
drop policy if exists "Authorized staff delete store images" on storage.objects;
create policy "Authorized staff upload store images" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'store-images' and (
      ((storage.foldername(name))[1] = 'products' and public.has_store_permission('products')) or
      ((storage.foldername(name))[1] in ('categories','subcategories') and public.has_store_permission('categories')) or
      ((storage.foldername(name))[1] = 'branding' and public.store_is_owner())
    )
  );
create policy "Authorized staff update store images" on storage.objects
  for update to authenticated
  using (bucket_id = 'store-images' and (
      ((storage.foldername(name))[1] = 'products' and public.has_store_permission('products')) or
      ((storage.foldername(name))[1] in ('categories','subcategories') and public.has_store_permission('categories')) or
      ((storage.foldername(name))[1] = 'branding' and public.store_is_owner())
    ))
  with check (bucket_id = 'store-images' and (
      ((storage.foldername(name))[1] = 'products' and public.has_store_permission('products')) or
      ((storage.foldername(name))[1] in ('categories','subcategories') and public.has_store_permission('categories')) or
      ((storage.foldername(name))[1] = 'branding' and public.store_is_owner())
    ));
create policy "Authorized staff delete store images" on storage.objects
  for delete to authenticated using (
    bucket_id = 'store-images' and (
      ((storage.foldername(name))[1] = 'products' and public.has_store_permission('products')) or
      ((storage.foldername(name))[1] in ('categories','subcategories') and public.has_store_permission('categories')) or
      ((storage.foldername(name))[1] = 'branding' and public.store_is_owner())
    )
  );

-- 8) فهارس مساعدة لعرض بيانات لوحة التحكم بسرعة.
create index if not exists orders_created_at_admin_idx on public.orders(created_at desc);
create index if not exists products_category_admin_idx on public.products(category_id);
create index if not exists products_subcategory_admin_idx on public.products(subcategory_id);

notify pgrst, 'reload schema';
