-- تقرير فحص فقط: لا يغيّر أي بيانات أو سياسات.
-- شغّله في Supabase SQL Editor بعد migrations ثم راجع النتائج.

-- A) كل أعمدة الجداول التي تعتمد عليها لوحة الإدارة.
select table_name, column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and table_name in (
    'categories','subcategories','products','orders','order_form_settings',
    'order_form_templates','store_settings','store_staff','notifications',
    'notification_settings','push_devices'
  )
order by table_name, ordinal_position;

-- B) كل سياسات RLS على جداول لوحة الإدارة؛ أي سياسة كتابة قديمة إضافية تحتاج مراجعة.
select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public'
  and tablename in (
    'categories','subcategories','products','orders','order_form_settings',
    'order_form_templates','store_settings','store_staff','notifications',
    'notification_settings','push_devices'
  )
order by tablename, policyname;

-- C) سياسات ملفات الصور.
select schemaname, tablename, policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'storage' and tablename = 'objects'
order by policyname;

-- D) وجود bucket الصور وإعداده.
select id, name, public, file_size_limit, allowed_mime_types
from storage.buckets
where id = 'store-images';

-- E) عدد النماذج النشطة؛ يجب أن تكون النتيجة 1 بعد اكتمال migrations.
select count(*) as active_order_forms
from public.order_form_templates
where is_active = true;
