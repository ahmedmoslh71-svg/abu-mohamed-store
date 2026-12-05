-- Optional visibility/required controls and customer success message.
alter table public.order_form_settings
  add column if not exists whatsapp_phone_visible boolean not null default true,
  add column if not exists whatsapp_phone_required boolean not null default false,
  add column if not exists address_visible boolean not null default true,
  add column if not exists address_required boolean not null default true,
  add column if not exists notes_visible boolean not null default true,
  add column if not exists notes_required boolean not null default false,
  add column if not exists same_whatsapp_visible boolean not null default true,
  add column if not exists success_message text not null default 'تم إرسال طلبك بنجاح. شكرًا لك.';
notify pgrst, 'reload schema';

-- Keep server-side order validation in sync with owner-selected required fields.
drop policy if exists "Customers can submit orders" on public.orders;
create policy "Customers can submit orders" on public.orders
  for insert to anon, authenticated
  with check (
    coalesce(length(trim(customer_name)), 0) between 1 and 120
    and coalesce(length(trim(customer_phone)), 0) between 6 and 30
    and (
      not coalesce((select address_required from public.order_form_settings where id = 1), true)
      or coalesce(length(trim(customer_address)), 0) between 1 and 500
    )
    and (
      not coalesce((select whatsapp_phone_required from public.order_form_settings where id = 1), false)
      or coalesce(length(trim(whatsapp_phone)), 0) between 6 and 30
    )
    and (
      not coalesce((select notes_required from public.order_form_settings where id = 1), false)
      or coalesce(length(trim(notes)), 0) between 1 and 1000
    )
    and jsonb_typeof(items) = 'array'
    and jsonb_array_length(items) between 1 and 100
    and total >= 0
    and status = 'new'
  );
notify pgrst, 'reload schema';
