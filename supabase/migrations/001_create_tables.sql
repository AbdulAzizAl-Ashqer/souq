-- ================================================================
-- المرحلة 1: تصميم قاعدة البيانات — "رفوف المستودع"
-- ================================================================
-- كل جدول = رف. كل سطر (row) = غرض على الرف. كل عمود (column) = معلومة عن الغرض.
--
-- profiles ───┐
-- (الزبائن)    │ 1 زبون ← عنده كذا طلب
-- ▼
-- orders ───┐
-- (الطلبات)  │ 1 طلب ← فيه كذا منتج
-- ▼
-- order_items ◄─── products
-- (محتوى الطلب)      (المنتجات)
-- ================================================================


-- ────────────────────────────────────────────────────────────────
-- 1) profiles: معلومات إضافية عن كل مستخدم
-- ────────────────────────────────────────────────────────────────
-- Supabase عنده جدول جاهز اسمه auth.users فيه الإيميل وكلمة السر (مشفّرة).
-- ما بنلمسه. بنعمل جدول تاني "مربوط فيه" لنحط معلوماتنا: الاسم والدور.
create table public.profiles (
  -- نفس رقم المستخدم بجدول auth.users (references = "مربوط بـ")
  -- on delete cascade = إذا انحذف المستخدم، انحذف بروفايله معه
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text,
  -- الدور: زبون عادي أو أدمن. check = قاعدة ما بتسمح بأي قيمة تانية
  role text not null default 'customer' check (role in ('customer', 'admin')),
  created_at timestamptz not null default now()
);


-- ────────────────────────────────────────────────────────────────
-- 2) products: المنتجات
-- ────────────────────────────────────────────────────────────────
create table public.products (
  -- رقم بيزيد لحاله: 1، 2، 3... (identity)
  id bigint generated always as identity primary key,
  name text not null,                      -- not null = إجباري
  description text,                        -- اختياري
  -- السعر بالسنتات مش بالدولار! 12.50$ ← 1250
  -- ليش؟ الكمبيوتر بيغلط بالكسور (0.1 + 0.2 = 0.30000000000000004)
  -- والأرقام الصحيحة ما فيها غلط. وكمان Stripe بيشتغل بالسنتات.
  price_cents integer not null check (price_cents > 0),
  image_url text,                          -- رابط الصورة (المرحلة 3)
  stock integer not null default 0 check (stock >= 0),  -- الكمية بالمخزن
  is_active boolean not null default true, -- نخفي المنتج بدل ما نحذفه
  created_at timestamptz not null default now()
);


-- ────────────────────────────────────────────────────────────────
-- 3) orders: الطلبات
-- ────────────────────────────────────────────────────────────────
create table public.orders (
  id bigint generated always as identity primary key,
  -- مين صاحب الطلب؟ مربوط بجدول profiles
  user_id uuid not null references public.profiles (id) on delete cascade,
  -- حالة الطلب: بيستنى الدفع ← مدفوع ← انشحن (أو انلغى)
  status text not null default 'pending'
    check (status in ('pending', 'paid', 'shipped', 'cancelled')),
  total_cents integer not null check (total_cents >= 0),
  -- رقم عملية الدفع عند Stripe (المرحلة 6). unique = ما بيتكرر
  stripe_payment_intent_id text unique,
  created_at timestamptz not null default now()
);


-- ────────────────────────────────────────────────────────────────
-- 4) order_items: شو جوّا كل طلب
-- ────────────────────────────────────────────────────────────────
-- ليش جدول لحاله؟ لأن الطلب الواحد فيه كذا منتج، وكل منتج بكمية.
-- ما بينفع نحط "قائمة" بعمود واحد — قاعدة البيانات بتحب كل معلومة بمكانها.
create table public.order_items (
  id bigint generated always as identity primary key,
  order_id bigint not null references public.orders (id) on delete cascade,
  -- on delete restrict = ممنوع تحذف منتج إذا في طلبات عليه
  product_id bigint not null references public.products (id) on delete restrict,
  quantity integer not null check (quantity > 0),
  -- "صورة" عن السعر وقت الشراء.
  -- لو غيّرنا سعر المنتج بكرا، الطلبات القديمة لازم تضل بسعرها الأصلي.
  unit_price_cents integer not null check (unit_price_cents >= 0)
);


-- ────────────────────────────────────────────────────────────────
-- 5) فهارس (Indexes): زي فهرس الكتاب
-- ────────────────────────────────────────────────────────────────
-- بدونها، "جيبلي طلبات أحمد" = يقرا كل الطلبات وحدة وحدة.
-- معها = يروح مباشرة. لازم نعملها لكل عمود مربوط بجدول تاني.
create index orders_user_id_idx on public.orders (user_id);
create index order_items_order_id_idx on public.order_items (order_id);
create index order_items_product_id_idx on public.order_items (product_id);


-- ────────────────────────────────────────────────────────────────
-- 6) الحماية: قفلنا كل الرفوف (RLS)
-- ────────────────────────────────────────────────────────────────
-- تذكر: المفتاح العام موجود بالتطبيق، يعني أي حدا بيقدر ياخده.
-- بدون RLS، أي حدا بالمفتاح بيقدر يقرا ويعدّل كل الجداول!
-- لما نشغّل RLS، الجدول بيصير مقفول كلياً، وما بيفتح إلا بـ "سياسة" (policy).
alter table public.profiles    enable row level security;
alter table public.products    enable row level security;
alter table public.orders      enable row level security;
alter table public.order_items enable row level security;

-- السياسة الوحيدة هلأ: أي حدا بيقدر "يشوف" المنتجات المعروضة.
-- (باقي الجداول مقفولة كلياً — رح نفتحها بحذر بالمراحل 2 و 4 و 5)
create policy "Anyone can view active products"
  on public.products
  for select                     -- select = قراءة بس
  to anon, authenticated         -- الزوار + المسجلين
  using (is_active = true);      -- بس المنتجات المعروضة
