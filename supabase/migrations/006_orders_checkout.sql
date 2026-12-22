-- ================================================================
-- الطلبات والدفع
-- ================================================================
-- القاعدة الذهبية: التطبيق ما بيحدد السعر أبداً.
-- التطبيق بيقول "بدي منتج 3 × 2" بس، والقاعدة هي اللي بتحسب السعر
-- من جدول products. ليش؟ لأن أي حدا بيقدر يعدّل التطبيق ويبعت "السعر = 1 سنت".
--
-- مسار الطلب:
-- التطبيق ← place_order()  ← طلب "pending" (بانتظار الدفع)
-- Edge Function ← Stripe Checkout ← الزبون بيدفع
-- Stripe ← webhook ← mark_order_paid() ← "paid" + ينقص المخزون
-- ================================================================

-- معلومات إضافية على الطلب
alter table public.orders
  add column shipping_cents integer not null default 0 check (shipping_cents >= 0),
  add column shipping_address jsonb,
  add column stripe_checkout_session_id text unique,
  add column paid_at timestamptz;


-- ────────────────────────────────────────────────────────────────
-- القراءة: كل زبون بيشوف طلباته هو بس
-- ────────────────────────────────────────────────────────────────
create policy "Users can view own orders"
  on public.orders for select
  to authenticated
  using (user_id = (select auth.uid()));

create policy "Users can view own order items"
  on public.order_items for select
  to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = order_id and o.user_id = (select auth.uid())
    )
  );

-- ما في سياسة insert/update ← التطبيق ما بيقدر يكتب على الطلبات مباشرة.
-- الكتابة بس عن طريق الدوال تحت (اللي بتفحص كل شي).


-- ────────────────────────────────────────────────────────────────
-- place_order: إنشاء طلب من السلة
-- p_items = [{"product_id": 3, "qty": 2}, ...]
-- p_address = {"name": "...", "phone": "...", "city": "...", "line": "..."}
-- ────────────────────────────────────────────────────────────────
create or replace function public.place_order(p_items jsonb, p_address jsonb)
returns bigint
language plpgsql
security definer          -- بتشتغل بصلاحيات صاحبها (عشان تتجاوز RLS بأمان)
set search_path = ''      -- حماية: ما بتدوّر على جداول بأماكن غريبة
as $$
declare
  v_user uuid := auth.uid();
  v_order_id bigint;
  v_subtotal integer := 0;
  v_shipping integer;
  v_item jsonb;
  v_product public.products%rowtype;
  v_qty integer;
begin
  if v_user is null then
    raise exception 'not_authenticated';
  end if;

  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'empty_cart';
  end if;

  if coalesce(trim(p_address->>'name'), '') = ''
     or coalesce(trim(p_address->>'phone'), '') = ''
     or coalesce(trim(p_address->>'city'), '') = ''
     or coalesce(trim(p_address->>'line'), '') = '' then
    raise exception 'invalid_address';
  end if;

  -- الطلب أول (المجموع منحدّثه بعد ما نحسبه)
  insert into public.orders (user_id, total_cents, shipping_address)
  values (v_user, 0, p_address)
  returning id into v_order_id;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := (v_item->>'qty')::integer;
    if v_qty is null or v_qty <= 0 then
      raise exception 'invalid_quantity';
    end if;

    select * into v_product
    from public.products
    where id = (v_item->>'product_id')::bigint and is_active;

    if not found then
      raise exception 'product_unavailable';
    end if;
    if v_qty > v_product.stock then
      raise exception 'out_of_stock:%', v_product.name;
    end if;

    -- السعر وقت الشراء — من القاعدة، مش من التطبيق
    insert into public.order_items (order_id, product_id, quantity, unit_price_cents)
    values (v_order_id, v_product.id, v_qty, v_product.price_cents);

    v_subtotal := v_subtotal + v_product.price_cents * v_qty;
  end loop;

  -- نفس قاعدة التطبيق: شحن مجاني من 50$، غير هيك 5$
  v_shipping := case when v_subtotal >= 5000 then 0 else 500 end;

  update public.orders
  set total_cents = v_subtotal + v_shipping,
      shipping_cents = v_shipping
  where id = v_order_id;

  return v_order_id;
end;
$$;

revoke execute on function public.place_order(jsonb, jsonb) from public, anon;
grant execute on function public.place_order(jsonb, jsonb) to authenticated;


-- ────────────────────────────────────────────────────────────────
-- mark_order_paid: بتنادى من السيرفر بس (Edge Function بالمفتاح السري)
-- آمنة لو انندهت مرتين (idempotent): إذا الطلب مدفوع أصلاً ← ما بتعمل شي
-- ────────────────────────────────────────────────────────────────
create or replace function public.mark_order_paid(
  p_order_id bigint,
  p_payment_intent text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.orders
  set status = 'paid',
      paid_at = now(),
      stripe_payment_intent_id = p_payment_intent
  where id = p_order_id and status = 'pending';

  if not found then
    return; -- مدفوع من قبل، أو مش موجود
  end if;

  -- ننقّص المخزون
  update public.products p
  set stock = greatest(p.stock - oi.quantity, 0)
  from public.order_items oi
  where oi.order_id = p_order_id and oi.product_id = p.id;
end;
$$;

-- ممنوع على التطبيق كلياً — بس service_role (السيرفر)
revoke execute on function public.mark_order_paid(bigint, text) from public, anon, authenticated;
grant execute on function public.mark_order_paid(bigint, text) to service_role;
