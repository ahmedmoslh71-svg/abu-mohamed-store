-- Make this migration safe even if migration ordering differs; this is the verified owner UID.
create or replace function public.store_is_owner()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select (select auth.uid()) = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid;
$$;
revoke all on function public.store_is_owner() from public;
grant execute on function public.store_is_owner() to authenticated;

-- Multiple owner-managed order form templates; one active template is public.
-- Requires 20261202_staff_permissions.sql (public.store_is_owner()).
create table if not exists public.order_form_templates (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 100),
  settings jsonb not null default '{}'::jsonb check (jsonb_typeof(settings) = 'object'),
  is_active boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Normalize legacy/manual duplicates before enforcing the single-active-template rule.
with ranked_active as (
  select id, row_number() over (order by created_at, id) as rn
  from public.order_form_templates
  where is_active = true
)
update public.order_form_templates t
set is_active = false, updated_at = now()
from ranked_active r
where t.id = r.id and r.rn > 1;

create unique index if not exists order_form_templates_one_active_idx
  on public.order_form_templates (is_active)
  where is_active = true;

alter table public.order_form_templates enable row level security;
grant select on public.order_form_templates to anon, authenticated;
grant insert, update, delete on public.order_form_templates to authenticated;

drop policy if exists "Public reads active order form template" on public.order_form_templates;
create policy "Public reads active order form template"
  on public.order_form_templates for select to anon, authenticated
  using (is_active = true);

drop policy if exists "Owner manages order form templates" on public.order_form_templates;
create policy "Owner manages order form templates"
  on public.order_form_templates for all to authenticated
  using (public.store_is_owner())
  with check (public.store_is_owner());

-- Migrate the existing single form into the new template list, preserving its settings.
insert into public.order_form_templates (name, settings, is_active)
select 'النموذج الأساسي', to_jsonb(s) - 'id' - 'updated_at', true
from public.order_form_settings s
where s.id = 1
  and not exists (select 1 from public.order_form_templates);

-- Ensure a usable default template exists even if the legacy settings row was absent.
insert into public.order_form_templates (name, settings, is_active)
select 'النموذج الأساسي',
  '{
    "customer_name_label":"الاسم",
    "customer_phone_label":"رقم الموبايل",
    "whatsapp_phone_label":"رقم موبايل واتساب للتواصل",
    "address_label":"العنوان بالتفصيل",
    "notes_label":"الملاحظات",
    "same_whatsapp_label":"رقم الواتساب هو نفس رقم الموبايل",
    "submit_label":"إرسال الطلب",
    "whatsapp_phone_visible":true,
    "whatsapp_phone_required":false,
    "address_visible":true,
    "address_required":true,
    "notes_visible":true,
    "notes_required":false,
    "same_whatsapp_visible":true,
    "success_message":"تم إرسال طلبك بنجاح. شكرًا لك."
  }'::jsonb,
  true
where not exists (select 1 from public.order_form_templates);

-- Recover to one active template if an earlier manual change left none active.
update public.order_form_templates
set is_active = true, updated_at = now()
where id = (
  select id from public.order_form_templates
  where not exists (select 1 from public.order_form_templates where is_active = true)
  order by created_at, id limit 1
)
  and not exists (select 1 from public.order_form_templates where is_active = true);

create or replace function public.set_active_order_form_template(template_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.store_is_owner() then
    raise exception 'Only the store owner can activate an order form template';
  end if;
  if not exists (select 1 from public.order_form_templates t where t.id = template_id) then
    raise exception 'Order form template not found';
  end if;
  update public.order_form_templates set is_active = false
    where is_active = true and id <> template_id;
  update public.order_form_templates
    set is_active = true, updated_at = now()
    where id = template_id;
end;
$$;

revoke all on function public.set_active_order_form_template(uuid) from public;
grant execute on function public.set_active_order_form_template(uuid) to authenticated;

notify pgrst, 'reload schema';

-- Persist values entered into custom, owner-defined form fields.
alter table public.orders
  add column if not exists custom_fields jsonb not null default '{}'::jsonb;

-- Validate customer-submitted orders against the currently active template,
-- not the legacy singleton settings row.
drop policy if exists "Customers can submit orders" on public.orders;
create policy "Customers can submit orders" on public.orders
  for insert to anon, authenticated
  with check (
    coalesce(length(trim(customer_name)), 0) between 1 and 120
    and coalesce(length(trim(customer_phone)), 0) between 6 and 30
    and (
      not coalesce((select (settings ->> 'address_required')::boolean
        from public.order_form_templates where is_active = true limit 1), true)
      or coalesce(length(trim(customer_address)), 0) between 1 and 500
    )
    and (
      not coalesce((select (settings ->> 'whatsapp_phone_required')::boolean
        from public.order_form_templates where is_active = true limit 1), false)
      or coalesce(length(trim(whatsapp_phone)), 0) between 6 and 30
    )
    and (
      not coalesce((select (settings ->> 'notes_required')::boolean
        from public.order_form_templates where is_active = true limit 1), false)
      or coalesce(length(trim(notes)), 0) between 1 and 1000
    )
    and jsonb_typeof(items) = 'array'
    and jsonb_typeof(custom_fields) = 'object'
    and not exists (
      select 1
      from jsonb_array_elements(coalesce((
        select settings -> 'custom_fields'
        from public.order_form_templates where is_active = true limit 1
      ), '[]'::jsonb)) f
      where coalesce((f ->> 'visible')::boolean, true)
        and coalesce((f ->> 'required')::boolean, false)
        and coalesce(length(trim(custom_fields -> (f ->> 'id') ->> 'value')), 0) = 0
    )
    and jsonb_array_length(items) between 1 and 100
    and total >= 0
    and status = 'new'
  );

notify pgrst, 'reload schema';
