-- ================================================================
-- المرحلة 2: تسجيل الدخول — تجهيز السيرفر
-- ================================================================
-- لما حدا يعمل حساب، Supabase بيضيفه لجدول auth.users (الإيميل + كلمة السر مشفّرة).
-- بس إحنا بدنا كمان سطر بجدول profiles (الاسم + الدور).
-- الحل: "Trigger" = كود بيشتغل أوتوماتيك لما يصير حدث معين.
-- ================================================================


-- ────────────────────────────────────────────────────────────────
-- 1) الدالة: "لما ينضاف مستخدم جديد، اعمله بروفايل"
-- ────────────────────────────────────────────────────────────────
create or replace function public.handle_new_user()
returns trigger
language plpgsql
-- security definer = الدالة بتشتغل بصلاحيات صاحبها (الأدمن)، مش المستخدم.
-- لازم هيك لأن المستخدم الجديد ما عنده صلاحية يكتب بـ profiles.
security definer
-- set search_path = '' = حماية: الدالة ما بتدوّر على جداول إلا بالاسم الكامل
-- (public.profiles) — بيمنع حدا يخدعها بجدول مزيّف بنفس الاسم.
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name)
  values (
    new.id,                                   -- new = المستخدم اللي انضاف هلأ
    new.raw_user_meta_data ->> 'full_name'    -- الاسم اللي بعتناه من شاشة التسجيل
  );
  return new;
end;
$$;


-- ────────────────────────────────────────────────────────────────
-- 2) الـ Trigger: اربط الدالة بحدث "إضافة مستخدم"
-- ────────────────────────────────────────────────────────────────
create trigger on_auth_user_created
  after insert on auth.users          -- بعد ما ينضاف سطر لـ auth.users
  for each row
  execute function public.handle_new_user();


-- ────────────────────────────────────────────────────────────────
-- 3) سياسات profiles: كل واحد بيشوف ويعدّل بروفايله بس
-- ────────────────────────────────────────────────────────────────
-- auth.uid() = رقم المستخدم اللي عامل الطلب هلأ (من التوكن تبعه)
-- (select auth.uid()) بين قوسين = أسرع، بتنحسب مرة وحدة بدل مرة لكل سطر

create policy "Users can view own profile"
  on public.profiles
  for select
  to authenticated                     -- المسجلين بس
  using (id = (select auth.uid()));    -- السطر تبعه هو بس

create policy "Users can update own profile"
  on public.profiles
  for update
  to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));


-- ────────────────────────────────────────────────────────────────
-- 4) ثغرة لازم نسكّرها: "خليني أدمن!"
-- ────────────────────────────────────────────────────────────────
-- السياسة فوق بتسمح للمستخدم يعدّل سطره... يعني ممكن يغيّر role لـ 'admin' 
-- الحل: منسمحله يعدّل عمود full_name بس، مش كل الأعمدة.
revoke update on public.profiles from authenticated;
grant update (full_name) on public.profiles to authenticated;


-- ────────────────────────────────────────────────────────────────
-- 5) سكّرنا الدالة عن العالم
-- ────────────────────────────────────────────────────────────────
-- الفاحص الأمني تبع Supabase نبّهنا: أي دالة بـ public بتصير متاحة عبر الإنترنت
-- على /rest/v1/rpc/... — والدالة هاي "security definer" (بصلاحيات أدمن).
-- الـ Trigger بيضل شغال عادي، بس ما حدا من برا بيقدر يناديها.
revoke execute on function public.handle_new_user() from public, anon, authenticated;
