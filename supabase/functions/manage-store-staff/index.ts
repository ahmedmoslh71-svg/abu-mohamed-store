import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const OWNER_UID = '71beec2b-888a-4a5f-916b-a7796d8c03f0';
const permissionKeys = ['products', 'categories', 'orders', 'notifications'] as const;
type PermissionKey = typeof permissionKeys[number];

function response(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, 'Content-Type': 'application/json' } });
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (req.method !== 'POST') return response({ error: 'Method not allowed' }, 405);

  const authHeader = req.headers.get('Authorization');
  if (!authHeader) return response({ error: 'يجب تسجيل الدخول أولًا.' }, 401);
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const callerClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authHeader } }, auth: { persistSession: false } });
  const { data: { user }, error: userError } = await callerClient.auth.getUser();
  if (userError || !user || user.id !== OWNER_UID) return response({ error: 'هذه الوظيفة متاحة للمالك الرئيسي فقط.' }, 403);

  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });
  try {
    const body = await req.json();
    const action = String(body.action || '');

    if (action === 'list') {
      const { data, error } = await admin.from('store_staff').select('user_id,email,permissions,is_active,invited_at,updated_at').order('invited_at', { ascending: false });
      if (error) throw error;
      return response({ staff: data || [] });
    }

    if (action === 'invite') {
      const email = String(body.email || '').trim().toLowerCase();
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return response({ error: 'اكتب بريدًا إلكترونيًا صحيحًا.' }, 400);
      const permissions = sanitizePermissions(body.permissions);
      const { data, error } = await admin.auth.admin.inviteUserByEmail(email);
      if (error) throw error;
      const { error: saveError } = await admin.from('store_staff').upsert({
        user_id: data.user.id, email, permissions, is_active: true, updated_at: new Date().toISOString(),
      }, { onConflict: 'user_id' });
      if (saveError) throw saveError;
      return response({ success: true, message: 'تم إرسال دعوة الدخول وحفظ الصلاحيات.' });
    }

    if (action === 'update') {
      const userId = String(body.user_id || '');
      if (!userId || userId === OWNER_UID) return response({ error: 'حساب غير صالح.' }, 400);
      const { data, error } = await admin.from('store_staff').update({ permissions: sanitizePermissions(body.permissions), updated_at: new Date().toISOString() }).eq('user_id', userId).select('user_id').maybeSingle();
      if (error) throw error;
      if (!data) return response({ error: 'الإداري المطلوب غير موجود.' }, 404);
      return response({ success: true, message: 'تم تحديث الصلاحيات.' });
    }

    if (action === 'deactivate') {
      const userId = String(body.user_id || '');
      if (!userId || userId === OWNER_UID) return response({ error: 'حساب غير صالح.' }, 400);
      const { data, error } = await admin.from('store_staff').update({ is_active: false, permissions: {}, updated_at: new Date().toISOString() }).eq('user_id', userId).select('user_id').maybeSingle();
      if (error) throw error;
      if (!data) return response({ error: 'الإداري المطلوب غير موجود.' }, 404);
      return response({ success: true, message: 'تم إيقاف صلاحيات هذا الإداري.' });
    }

    return response({ error: 'طلب غير معروف.' }, 400);
  } catch (error) {
    const message = error instanceof Error ? error.message : 'حدث خطأ غير متوقع.';
    return response({ error: message }, 400);
  }
});

function sanitizePermissions(input: unknown): Record<PermissionKey, boolean> {
  const value = input && typeof input === 'object' ? input as Record<string, unknown> : {};
  return {
    products: value.products === true,
    categories: value.categories === true,
    orders: value.orders === true,
    notifications: value.notifications === true,
  };
}
