<div align="center">

<img src="web/icons/Icon-192.png" width="88" alt="Souq logo"/>

# Souq — سوق

**A full-stack, Arabic-first e-commerce app built with Flutter, Supabase and Stripe.**

### [Try the live demo](https://abdulazizal-ashqer.github.io/souq/)

Create an account, add items to the cart, and pay with the Stripe test card `4242 4242 4242 4242` (any future date, any CVC). No real money is charged.

[![CI](https://github.com/AbdulAzizAl-Ashqer/souq/actions/workflows/ci.yml/badge.svg)](https://github.com/AbdulAzizAl-Ashqer/souq/actions/workflows/ci.yml)
[![Deploy](https://github.com/AbdulAzizAl-Ashqer/souq/actions/workflows/deploy-web.yml/badge.svg)](https://abdulazizal-ashqer.github.io/souq/)
![Flutter](https://img.shields.io/badge/Flutter-3.29-02569B?logo=flutter&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Postgres%20%7C%20RLS%20%7C%20Edge%20Functions-3ECF8E?logo=supabase&logoColor=white)
![Stripe](https://img.shields.io/badge/Stripe-Checkout-635BFF?logo=stripe&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-blue)

<img src="docs/screenshots/showcase.png" alt="Souq screenshots: sign in, home, product page" width="860"/>

</div>

Souq covers the whole loop: browsing products, a persistent cart, secure checkout, order tracking that updates live, and an admin dashboard for products and fulfilment.

The UI is Arabic-first (RTL). Its visual identity is drawn from the arched gateways of traditional souqs: product images sit in arch frames, and the motion is designed to feel native on iOS.


---

## Features

**Shopping**
- Product catalogue with categories, search, and a featured carousel
- Product page with a hero transition: the image morphs from an arch into a full-bleed photo
- Cart stored on the device, with quantity limits based on stock, swipe-to-delete with undo, and a free-shipping progress bar
- Swipeable tab navigation in the style of iOS Telegram, with iOS swipe-back on detail pages

**Checkout & orders**
- Stripe Checkout (hosted payment page), so card data never touches the app
- Prices calculated on the server: the client only sends product IDs and quantities
- Payment verified on the server, both on return to the app and through a signed Stripe webhook
- Animated receipt-printer confirmation built from the real order data
- Order history with a tracking timeline (placed, paid, shipped), plus resume payment and cancel for unpaid orders
- Live status updates through Supabase Realtime

**Admin**
- Dashboard with revenue, paid orders, orders to ship, and low-stock count
- Order list with status filters and one-tap "mark as shipped", which the customer sees instantly
- Product create and edit, with image upload to Supabase Storage
- Hide and show products instead of deleting them, so past orders stay intact

---

## Tech stack

| Layer | Choice |
|---|---|
| UI | Flutter 3.29 (web and Android), Material 3, `flutter_animate`, Readex Pro |
| State | Riverpod 3 |
| Routing | go_router 17 (`StatefulShellRoute` + custom `PageView` shell) |
| Backend | Supabase: Postgres + Row Level Security, Auth, Storage, Realtime, Edge Functions (Deno) |
| Payments | Stripe Checkout (test mode) + webhooks |

---

## Architecture

```
lib/
├── core/                 # theme, router, Supabase client, shared widgets
└── features/
    ├── auth/             # sign in / sign up, profile
    ├── products/         # catalogue, product page
    ├── cart/             # cart state stored on the device
    ├── orders/           # checkout, receipt, order history, realtime
    ├── account/
    └── admin/            # dashboard, product form
        ├── data/         #   repositories (Supabase calls)
        ├── application/  #   Riverpod providers
        ├── domain/       #   models
        └── presentation/ #   screens & widgets

supabase/
├── migrations/           # schema, RLS policies, RPCs (applied in order)
└── functions/
    ├── checkout/         # create / confirm / cancel a Stripe Checkout session
    └── stripe-webhook/   # signed webhook that marks orders as paid
```

### Payment flow

```
App ──place_order(items, address)──► Postgres  (prices read from `products`, order = pending)
App ──invoke checkout:create──────► Edge Function ──► Stripe Checkout Session
App ──redirect──► Stripe hosted page ──► customer pays
Stripe ──redirect──► /checkout/success ──invoke checkout:confirm──► Edge Function asks Stripe
Stripe ──webhook (signed)──► stripe-webhook ──► mark_order_paid()  (status = paid, stock decremented)
```

`mark_order_paid` is idempotent, so the redirect and the webhook can both call it safely.

### Security model

- **RLS on every table.** Customers can read only their own orders. There are no insert or update policies on orders; all writes go through `SECURITY DEFINER` functions that validate their input.
- **Server-side pricing.** `place_order` ignores anything price-related coming from the client.
- **Service-role-only functions.** `mark_order_paid` can be executed only by `service_role`, which means only the Edge Functions.
- **Column-level grants.** Admins can update `orders.status` and nothing else.
- **Admin role is set only in the database.** It is checked by `is_admin()` inside RLS policies; hiding the admin screen in the UI is only a convenience.
- **Storage.** The `product-images` bucket is publicly readable, and only admins can write to it.
- **Secrets.** The Stripe secret key and webhook secret live only in Edge Function secrets. The app ships only the Supabase publishable key.

---

## Getting started

### 1. Supabase
1. Create a Supabase project.
2. Run the SQL files in `supabase/migrations/` in order.
3. Deploy the Edge Functions:
   ```bash
   supabase functions deploy checkout
   supabase functions deploy stripe-webhook --no-verify-jwt
   ```
4. Add the Edge Function secrets:
   ```bash
   supabase secrets set STRIPE_SECRET_KEY=sk_test_... STRIPE_WEBHOOK_SECRET=whsec_...
   # optional; defaults to http://localhost:5000
   supabase secrets set ALLOWED_ORIGINS=http://localhost:5000
   ```
5. Make yourself an admin:
   ```sql
   update public.profiles set role = 'admin' where id = '<your-user-id>';
   ```

### 2. Stripe
In test mode, create a webhook endpoint pointing to
`https://<project>.supabase.co/functions/v1/stripe-webhook`
for `checkout.session.completed` and `checkout.session.async_payment_succeeded`.

### 3. App
```bash
cp env.example.json env.json      # fill in SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY
flutter pub get
flutter run -d chrome --web-port 5000 --dart-define-from-file=env.json
```

Pay with the test card **4242 4242 4242 4242**, any future expiry date, and any CVC.

---

## Tests

```bash
flutter test
```

Unit tests cover price formatting, form validation, order parsing (including rows hidden by RLS) and cart totals and shipping rules. CI runs format, analyze and tests on every push.

## Learning notes

- [`LEARNING.md`](LEARNING.md): a step-by-step journal, written in Arabic, of how each part was built and why.
- [`APP_MAP.md`](APP_MAP.md) and [`docs/app-map.pdf`](docs/app-map.pdf): a reusable roadmap for building any app with this stack.

## License

[MIT](LICENSE) © Abdalaziz Alashqar
