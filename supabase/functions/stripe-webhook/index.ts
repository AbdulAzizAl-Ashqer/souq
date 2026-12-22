// ============================================================
// Edge Function: stripe-webhook — "جرس" بيرنّه Stripe لما الدفع ينجح.
// ليش منحتاجه؟ لو الزبون دفع وسكّر المتصفح قبل ما يرجع للتطبيق،
// Stripe لسا بيخبّرنا ← الطلب بيصير "مدفوع" بكل الأحوال.
//
// ما في تسجيل دخول هون (verify_jwt = false) لأنه Stripe اللي بيتصل،
// بس منتحقق من "التوقيع": كل رسالة من Stripe مختومة بسر مشترك.
// ============================================================
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import Stripe from "npm:stripe@17";

const stripe = new Stripe(Deno.env.get("STRIPE_SECRET_KEY") ?? "");
const cryptoProvider = Stripe.createSubtleCryptoProvider();

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

Deno.serve(async (req) => {
  const signature = req.headers.get("stripe-signature") ?? "";
  const body = await req.text();

  let event: Stripe.Event;
  try {
    event = await stripe.webhooks.constructEventAsync(
      body,
      signature,
      Deno.env.get("STRIPE_WEBHOOK_SECRET") ?? "",
      undefined,
      cryptoProvider,
    );
  } catch (err) {
    console.error("Stripe signature verification failed:", err);
    return new Response("bad signature", { status: 400 });
  }

  if (
    event.type === "checkout.session.completed" ||
    event.type === "checkout.session.async_payment_succeeded"
  ) {
    const session = event.data.object as Stripe.Checkout.Session;
    const orderId = Number(session.metadata?.order_id);
    if (session.payment_status === "paid" && orderId) {
      const { error } = await admin.rpc("mark_order_paid", {
        p_order_id: orderId,
        p_payment_intent: String(session.payment_intent ?? ""),
      });
      if (error) {
        console.error(error);
        return new Response("db error", { status: 500 }); // Stripe بيعيد المحاولة
      }
    }
  }

  return Response.json({ received: true });
});
