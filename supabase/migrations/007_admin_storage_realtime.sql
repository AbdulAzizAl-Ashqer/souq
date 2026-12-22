-- ================================================================
-- لوحة الأدمن + رفع الصور + التحديث المباشر
-- ================================================================
-- الأدمن = profiles.role = 'admin'. ما في زر بالتطبيق بيعمل حدا أدمن؛
-- هاد بيتغيّر من القاعدة بس (هيك ما حدا بيقدر يرقّي حاله).
-- ================================================================

-- دالة مساعدة: "المستخدم الحالي أدمن؟"
-- security definer ← بتقرا profiles حتى لو RLS مسكّر
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role = 'admin'
  );
$$;

revoke execute on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;


-- ────────────────────────────────────────────────────────────────
-- المنتجات: الأدمن بيشوف الكل (حتى المخفية)، وبيضيف وبيعدّل
-- ما في حذف ← بنخفي المنتج (is_active = false) عشان الطلبات القديمة
-- ────────────────────────────────────────────────────────────────
create policy "Admins can view all products"
  on public.products for select to authenticated
  using ((select public.is_admin()));

create policy "Admins can insert products"
  on public.products for insert to authenticated
  with check ((select public.is_admin()));

create policy "Admins can update products"
  on public.products for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));


-- ────────────────────────────────────────────────────────────────
-- الطلبات: الأدمن بيشوف الكل، وبيغيّر "الحالة" بس (مش المبلغ!)
-- ────────────────────────────────────────────────────────────────
create policy "Admins can view all orders"
  on public.orders for select to authenticated
  using ((select public.is_admin()));

create policy "Admins can view all order items"
  on public.order_items for select to authenticated
  using ((select public.is_admin()));

create policy "Admins can update orders"
  on public.orders for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- صلاحية على مستوى العمود: التعديل مسموح على status بس
revoke update on public.orders from authenticated;
grant update (status) on public.orders to authenticated;

-- الأدمن بيشوف أسماء الزبائن (لقائمة الطلبات)
create policy "Admins can view all profiles"
  on public.profiles for select to authenticated
  using ((select public.is_admin()));


-- ────────────────────────────────────────────────────────────────
-- Storage: "رف الصور"
-- public = أي حدا بيقدر يفتح رابط الصورة (لازم، عشان الزبائن يشوفوها)
-- بس الرفع والتعديل والحذف للأدمن بس
-- ────────────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'product-images',
  'product-images',
  true,
  5242880, -- 5MB
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

create policy "Admins can upload product images"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'product-images' and (select public.is_admin()));

create policy "Admins can update product images"
  on storage.objects for update to authenticated
  using (bucket_id = 'product-images' and (select public.is_admin()));

create policy "Admins can delete product images"
  on storage.objects for delete to authenticated
  using (bucket_id = 'product-images' and (select public.is_admin()));


-- ────────────────────────────────────────────────────────────────
-- Realtime: لما حالة الطلب تتغيّر، الزبون بيشوفها فوراً
-- (Realtime بيحترم RLS ← كل زبون بيوصله تحديث طلباته بس)
-- ────────────────────────────────────────────────────────────────
alter publication supabase_realtime add table public.orders;
