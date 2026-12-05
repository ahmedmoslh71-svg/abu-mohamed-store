-- Owner-controlled staff accounts and granular permissions.
-- Safe to re-run. Owner UID is the verified store owner.

create table if not exists public.store_staff (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  permissions jsonb not null default '{}'::jsonb,
  is_active boolean not null default true,
  invited_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint store_staff_permissions_object check (jsonb_typeof(permissions) = 'object')
);

create or replace function public.store_is_owner()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select (select auth.uid()) = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid;
$$;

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

revoke all on function public.store_is_owner() from public;
revoke all on function public.has_store_permission(text) from public;
grant execute on function public.store_is_owner() to authenticated;
grant execute on function public.has_store_permission(text) to authenticated;

alter table public.store_staff enable row level security;
grant select on public.store_staff to authenticated;
drop policy if exists "Owner reads store staff" on public.store_staff;
drop policy if exists "Staff reads own profile" on public.store_staff;
create policy "Owner reads store staff" on public.store_staff
  for select to authenticated using (public.store_is_owner());
create policy "Staff reads own profile" on public.store_staff
  for select to authenticated using (user_id = (select auth.uid()) and is_active = true);

-- Remove legacy broad admin policies that would otherwise bypass granular checks.
drop policy if exists "Admin manages categories" on public.categories;
drop policy if exists "Admin manages products" on public.products;
drop policy if exists "Store owner manages subcategories" on public.subcategories;
drop policy if exists "Store owner manages notifications" on public.notifications;
drop policy if exists "Store owner manages notification settings" on public.notification_settings;
drop policy if exists "Store owner reads orders" on public.orders;
drop policy if exists "Store owner updates orders" on public.orders;

drop policy if exists "Authorized staff manage categories" on public.categories;
create policy "Authorized staff manage categories" on public.categories
  for all to authenticated
  using (public.has_store_permission('categories'))
  with check (public.has_store_permission('categories'));
drop policy if exists "Authorized staff manage products" on public.products;
create policy "Authorized staff manage products" on public.products
  for all to authenticated
  using (public.has_store_permission('products'))
  with check (public.has_store_permission('products'));
drop policy if exists "Authorized staff manage subcategories" on public.subcategories;
create policy "Authorized staff manage subcategories" on public.subcategories
  for all to authenticated
  using (public.has_store_permission('categories'))
  with check (public.has_store_permission('categories'));
drop policy if exists "Authorized staff manage notifications" on public.notifications;
create policy "Authorized staff manage notifications" on public.notifications
  for all to authenticated
  using (public.has_store_permission('notifications'))
  with check (public.has_store_permission('notifications'));

drop policy if exists "Authorized staff manage notification settings" on public.notification_settings;
create policy "Authorized staff manage notification settings" on public.notification_settings
  for all to authenticated
  using (public.has_store_permission('notifications'))
  with check (public.has_store_permission('notifications'));
drop policy if exists "Authorized staff read orders" on public.orders;
create policy "Authorized staff read orders" on public.orders
  for select to authenticated using (public.has_store_permission('orders'));
drop policy if exists "Authorized staff update orders" on public.orders;
create policy "Authorized staff update orders" on public.orders
  for update to authenticated
  using (public.has_store_permission('orders'))
  with check (public.has_store_permission('orders'));

-- Owner-only order-form settings: remove previous policy and recreate safely.
drop policy if exists "Store owner manages order form labels" on public.order_form_settings;
create policy "Store owner manages order form labels" on public.order_form_settings
  for all to authenticated
  using (public.store_is_owner())
  with check (public.store_is_owner());

-- Replace known Storage policies with folder-specific least privilege.
drop policy if exists "Admin deletes store images" on storage.objects;
drop policy if exists "Admin updates store images" on storage.objects;
drop policy if exists "Admin uploads store images" on storage.objects;
drop policy if exists "Authorized staff upload store images" on storage.objects;
drop policy if exists "Authorized staff update store images" on storage.objects;
drop policy if exists "Authorized staff delete store images" on storage.objects;
drop policy if exists "Owner manages branding images" on storage.objects;
create policy "Authorized staff upload store images" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'store-images' and (
      ((storage.foldername(name))[1] = 'products' and public.has_store_permission('products')) or
      ((storage.foldername(name))[1] in ('categories','subcategories') and public.has_store_permission('categories')) or
      ((storage.foldername(name))[1] = 'branding' and public.store_is_owner())
    )
  );
create policy "Authorized staff update store images" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'store-images' and (
      ((storage.foldername(name))[1] = 'products' and public.has_store_permission('products')) or
      ((storage.foldername(name))[1] in ('categories','subcategories') and public.has_store_permission('categories')) or
      ((storage.foldername(name))[1] = 'branding' and public.store_is_owner())
    )
  )
  with check (
    bucket_id = 'store-images' and (
      ((storage.foldername(name))[1] = 'products' and public.has_store_permission('products')) or
      ((storage.foldername(name))[1] in ('categories','subcategories') and public.has_store_permission('categories')) or
      ((storage.foldername(name))[1] = 'branding' and public.store_is_owner())
    )
  );
create policy "Authorized staff delete store images" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'store-images' and (
      ((storage.foldername(name))[1] = 'products' and public.has_store_permission('products')) or
      ((storage.foldername(name))[1] in ('categories','subcategories') and public.has_store_permission('categories')) or
      ((storage.foldername(name))[1] = 'branding' and public.store_is_owner())
    )
  );
notify pgrst, 'reload schema';
