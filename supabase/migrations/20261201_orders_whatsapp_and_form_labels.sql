-- Order contact fields and owner-managed customer form labels.
-- Safe to run more than once.

create extension if not exists pgcrypto;

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_name text,
  customer_phone text,
  items jsonb not null default '[]'::jsonb,
  notes text,
  status text not null default 'new',
  created_at timestamptz not null default now()
);

alter table public.orders
  add column if not exists whatsapp_phone text,
  add column if not exists customer_address text,
  add column if not exists total numeric(12,2) not null default 0;

alter table public.orders enable row level security;
grant insert on public.orders to anon, authenticated;
grant select, update on public.orders to authenticated;

drop policy if exists "Customers can submit orders" on public.orders;
create policy "Customers can submit orders"
  on public.orders for insert to anon, authenticated
  with check (
    coalesce(length(trim(customer_name)), 0) between 1 and 120
    and coalesce(length(trim(customer_phone)), 0) between 6 and 30
    and coalesce(length(trim(customer_address)), 0) between 1 and 500
    and jsonb_typeof(items) = 'array'
    and jsonb_array_length(items) between 1 and 100
    and total >= 0
    and status = 'new'
  );

drop policy if exists "Store owner reads orders" on public.orders;
create policy "Store owner reads orders"
  on public.orders for select to authenticated
  using (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid);

drop policy if exists "Store owner updates orders" on public.orders;
create policy "Store owner updates orders"
  on public.orders for update to authenticated
  using (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid)
  with check (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid);

create table if not exists public.order_form_settings (
  id integer primary key check (id = 1),
  customer_name_label text not null default 'الاسم',
  customer_phone_label text not null default 'رقم الموبايل',
  whatsapp_phone_label text not null default 'رقم موبايل واتساب للتواصل',
  address_label text not null default 'العنوان بالتفصيل',
  notes_label text not null default 'الملاحظات',
  same_whatsapp_label text not null default 'رقم الواتساب هو نفس رقم الموبايل',
  submit_label text not null default 'إرسال الطلب',
  updated_at timestamptz not null default now()
);

insert into public.order_form_settings (id)
values (1)
on conflict (id) do nothing;

alter table public.order_form_settings enable row level security;
grant select on public.order_form_settings to anon, authenticated;
grant insert, update on public.order_form_settings to authenticated;

drop policy if exists "Public can read order form labels" on public.order_form_settings;
create policy "Public can read order form labels"
  on public.order_form_settings for select to anon, authenticated
  using (true);

drop policy if exists "Store owner manages order form labels" on public.order_form_settings;
create policy "Store owner manages order form labels"
  on public.order_form_settings for all to authenticated
  using (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid)
  with check (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid);

notify pgrst, 'reload schema';
