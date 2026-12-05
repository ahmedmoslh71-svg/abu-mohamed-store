-- ترقية متجر منظفات أبو محمد لدعم الأقسام الفرعية (آمنة على البيانات الحالية)
-- نفّذ هذا الملف مرة واحدة في Supabase > SQL Editor.
-- لا يحذف أو يغيّر أي قسم أو منتج موجود.

create table if not exists public.subcategories (
  id uuid primary key default gen_random_uuid(),
  category_id uuid not null references public.categories(id) on delete cascade,
  name text not null,
  sort_order integer not null default 0,
  image_url text,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

alter table public.products
  add column if not exists subcategory_id uuid null
  references public.subcategories(id) on delete set null;

create index if not exists subcategories_category_sort_idx
  on public.subcategories(category_id, sort_order);
create index if not exists products_subcategory_idx
  on public.products(subcategory_id);

alter table public.subcategories enable row level security;

-- القراءة العامة للأقسام الفرعية النشطة
 drop policy if exists "Public can read active subcategories" on public.subcategories;
create policy "Public can read active subcategories"
  on public.subcategories for select to anon, authenticated
  using (is_active = true);

-- الإدارة متاحة لنفس UUID صاحب المتجر المستخدم في سياسات الأقسام والمنتجات الحالية.
-- استبدل 71beec2b-888a-4a5f-916b-a7796d8c03f0 بنفس UUID الذي استخدمته في secure_policies.sql.
drop policy if exists "Store owner manages subcategories" on public.subcategories;
create policy "Store owner manages subcategories"
  on public.subcategories for all to authenticated
  using (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid)
  with check (auth.uid() = '71beec2b-888a-4a5f-916b-a7796d8c03f0'::uuid);

-- ملاحظة: إذا كان جدول products محميًا بسياسات المالك الموجودة بالفعل، لا تحتاج سياسة إضافية له.
-- عمود subcategory_id nullable؛ لذلك المنتجات القديمة تظل منتجات مباشرة داخل أقسامها الرئيسية.
