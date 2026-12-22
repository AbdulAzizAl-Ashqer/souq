// ============================================================
// Edge Function: checkout — "الكاشير" اللي عنده مفتاح Stripe السري.
// التطبيق ما بيشوف المفتاح السري أبداً؛ بيطلب من هالدالة بس.
//
// action = "create"  ← افتح صفحة دفع Stripe لطلب معيّن، ورجّع الرابط
// action = "confirm" ← بعد ما يرجع الزبون: اسأل Stripe "دفع فعلاً؟"
// action = "cancel"  ← إلغاء طلب ما اندفع (وبنسكّر صفحة الدفع عند Stripe
// عشان ما حدا يدفع على رابط قديم لطلب ملغى)
// ============================================================
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import Stripe from "npm:stripe@17";

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY") ?? "");

// مفتاح service_role ← بيتجاوز RLS. موجود بالسيرفر بس، أبداً بالتطبيق.
const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

// المواقع المسموح نرجع عليها بعد الدفع (حماية من روابط خبيثة).
// الرابط بيشمل المسار، لأن نسخة الديمو على GitHub Pages تحت /souq
const allowedOrigins = [
  ...(Deno.env.get("ALLOWED_ORIGINS") ?? "").split(","),
  "http://localhost:5000",
  "https://abdulazizal-ashqer.github.io/souq",
].map((s) => s.trim().replace(/\/+$/, "")).filter(Boolean);

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  try {
    if (!Deno.env.get("STRIPE_SECRET_KEY")) {
      return json({ error: "stripe_not_configured" }, 500);
    }

    // 1) مين الزبون؟ (من التوكن اللي بيبعته التطبيق)
    const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
    const { data: { user } } = await admin.auth.getUser(jwt);
    if (!user) return json({ error: "not_authenticated" }, 401);

    const { action, order_id, origin } = await req.json();

    // 2) جيب الطلب وتأكد إنه إله
    const { data: order } = await admin
      .from("orders")
      .select(
        "id, user_id, status, shipping_cents, stripe_checkout_session_id, order_items(quantity, unit_price_cents, products(name, image_url))",
      )
      .eq("id", order_id)
      .single();
    if (!order || order.user_id !== user.id) {
      return json({ error: "order_not_found" }, 404);
    }

    if (action === "confirm") {
      if (order.status !== "pending" || !order.stripe_checkout_session_id) {
        return json({ status: order.status });
      }
      const session = await stripe.checkout.sessions.retrieve(
        order.stripe_checkout_session_id,
      );
      if (session.payment_status === "paid") {
        await admin.rpc("mark_order_paid", {
          p_order_id: order.id,
          p_payment_intent: String(session.payment_intent ?? ""),
        });
        return json({ status: "paid" });
      }
      return json({ status: "pending" });
    }

    if (action === "cancel") {
      if (order.status !== "pending") return json({ status: order.status });
      if (order.stripe_checkout_session_id) {
        const session = await stripe.checkout.sessions.retrieve(
          order.stripe_checkout_session_id,
        );
        // دفع بآخر لحظة؟ ← ما منلغي، منسجّله مدفوع
        if (session.payment_status === "paid") {
          await admin.rpc("mark_order_paid", {
            p_order_id: order.id,
            p_payment_intent: String(session.payment_intent ?? ""),
          });
          return json({ status: "paid" });
        }
        if (session.status === "open") {
          await stripe.checkout.sessions.expire(session.id);
        }
      }
      await admin
        .from("orders")
        .update({ status: "cancelled" })
        .eq("id", order.id)
        .eq("status", "pending");
      return json({ status: "cancelled" });
    }

    if (action !== "create") return json({ error: "bad_action" }, 400);
    if (order.status !== "pending") return json({ error: "already_paid" }, 409);

    // صفحة دفع قديمة لنفس الطلب لسا مفتوحة؟ ← سكّرها (عشان ما ينْدفع مرتين)
    if (order.stripe_checkout_session_id) {
      const old = await stripe.checkout.sessions.retrieve(
        order.stripe_checkout_session_id,
      );
      if (old.payment_status === "paid") {
        await admin.rpc("mark_order_paid", {
          p_order_id: order.id,
          p_payment_intent: String(old.payment_intent ?? ""),
        });
        return json({ error: "already_paid" }, 409);
      }
      if (old.status === "open") await stripe.checkout.sessions.expire(old.id);
    }

    const base = allowedOrigins.includes(origin) ? origin : allowedOrigins[0];

    // 3) جهّز فاتورة Stripe من أسعار القاعدة (مش من التطبيق)
    // deno-lint-ignore no-explicit-any
    const lineItems: any[] = order.order_items.map((i: any) => ({
      quantity: i.quantity,
      price_data: {
        currency: "usd",
        unit_amount: i.unit_price_cents,
        product_data: {
          name: i.products.name,
          ...(i.products.image_url ? { images: [i.products.image_url] } : {}),
        },
      },
    }));
    if (order.shipping_cents > 0) {
      lineItems.push({
        quantity: 1,
        price_data: {
          currency: "usd",
          unit_amount: order.shipping_cents,
          product_data: { name: "الشحن" },
        },
      });
    }

    const session = await stripe.checkout.sessions.create({
      mode: "payment",
      line_items: lineItems,
      customer_email: user.email,
      client_reference_id: String(order.id),
      metadata: { order_id: String(order.id) },
      locale: "ar",
      success_url: `${base}/#/checkout/success?order=${order.id}`,
      cancel_url: `${base}/#/orders`,
    });

    await admin
      .from("orders")
      .update({ stripe_checkout_session_id: session.id })
      .eq("id", order.id);

    return json({ url: session.url });
  } catch (e) {
    console.error(e);
    return json({ error: "server_error" }, 500);
  }
});
