# ServeFlow

Mobile-first restaurant service board built with Next.js, TypeScript, Tailwind CSS and Supabase. The operational schema includes extension points for rooms and accounting in later phases.

## Setup

1. Install Node.js 20+ and npm, then run `npm install`.
2. Create a free project at [supabase.com](https://supabase.com), copy its project URL and anon key into `.env.local` using `.env.example` as a guide.
3. In Supabase SQL Editor, run every migration in `supabase/migrations` in date order, through `202610290008_owner_settings_portal.sql`.
4. Run `supabase/seed.sql` to add 3 sections, 12 tables, categories, and Kerala menu items in English, Malayalam, and Tamil.
5. For demo logins, set the service role key only in your local environment and run `node scripts/seed-users.mjs`. Demo accounts use `{role}@serveflow.local` and `SEED_PASSWORD`; change those credentials before use.
6. Run `npm run dev` and open `http://localhost:3000/en` for the public menu and online ordering.
7. Open `http://localhost:3000/en/dashboard` for the owner and staff workspace.

## Roles and security

Roles are stored in `profiles` and checked by Postgres RLS policies. Waiter role policies do not grant access to the dashboard's revenue or audit data. Audit entries are append-only, and order item status changes create status history rows. Owners and managers can create staff credentials from **Staff → Add staff**. Staff are created in Supabase Auth and assigned their selected portal role immediately. `SUPABASE_SERVICE_ROLE_KEY` is required only by the authenticated server endpoint and must be configured as a server-only Vercel environment variable (never `NEXT_PUBLIC_*` and never sent to the browser).

## Deploy to Vercel

Import the Git repository into Vercel, add `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, and server-only `SUPABASE_SERVICE_ROLE_KEY` to the project environment, deploy, then set the production URL in Supabase Auth's allowed redirect URLs. Apply database migrations before the deployment is used.

## Install the PWA

Open the deployed site in a supported mobile browser and choose **Install app** / **Add to Home Screen**. The manifest and icon are included. Offline operation is being extended through the local IndexedDB action queue; server sync handlers and complete conflict reconciliation remain to be integrated before relying on offline writes.

## Add a language

Add a JSON catalog under `messages/`, add the locale to `src/middleware.ts` and `src/app/[locale]/layout.tsx`, then translate every key in `messages/en.json`. Keep visible UI copy in catalogs.

## Phase 1 scope notes

The live floor, order lists, staff account creation, table order creation, kitchen ticket actions, task acceptance/completion, menu availability, billing records, staff roster, and audit list are backed by Supabase. Order creation writes its order and lines transactionally through `create_staff_order`; automatic GST bill creation and payment posting are handled by database triggers and a role-checked payment RPC; settings-based discount approvals, uploads, and full offline replay still need dedicated secure server actions before production rollout. RLS and seed users are supplied as a foundation; apply and review policies in a Supabase project before handling customer data.

Owners and managers use **Staff → Add staff** to set a staff member's email, password, language, and role. The staff member signs into the same app with those credentials and is routed to the sections allowed for that role. Waiters can create table orders from **Orders → New order**; selecting a dish adds it to the cart automatically, and Send to kitchen submits the order. Those orders appear in Kitchen. Housekeeping staff can accept and complete cleaning/maintenance tasks in **Tasks**. Apply `202610280001_staff_accounts_and_orders.sql` before using these workflows. Ensure `SUPABASE_SERVICE_ROLE_KEY` is present for Production and Preview in Vercel, then redeploy.

Owners and managers can also choose **Staff → Create sign-up link** to generate a public, single-use onboarding URL bound to the staff email and role. Staff enter their invited email, name, and choose their own password at `/{locale}/staff/join/{token}`. The invitation expires after seven days if unused; the resulting staff account does not expire. Apply `supabase/migrations/202610280002_public_staff_invites.sql` after the preceding migration. Share invite links privately.

## Phase 2: rooms, stays and cash

Apply `supabase/migrations/202610260002_rooms_bookings_cash.sql` after the Phase 1 migration. It adds room types and inventory, weekday/weekend/seasonal rates, bookings with a database exclusion constraint against double assignment, booking advances, guest booking requests, folio charges and GST folio invoices, expenses, cash closings, email event records, cancellation refund calculation, and a cash expectation RPC. The room and booking request seed adds six rooms across two types and rate examples.

Front desk users can use the **Bookings**, **Rooms**, and **Guest folio** screens. Owner, manager, and accountant users can access cash close and expenses according to their RLS policy. Housekeeping receives room turnover tasks when a booking checks out and can complete cleaning tasks as the assigned staff member. Guest booking requests use `/{locale}/stay`; the front desk confirms by creating a booking. The existing public table ordering route remains `/{locale}/g/{table-qr-token}`. The staff workspace is at `/{locale}/dashboard`.

Booking confirmation, cancellation, and folio receipt templates are provided in English, Malayalam, and Tamil under `messages/emails`. To send messages, set `RESEND_API_KEY` and a verified sender in `EMAIL_FROM`; the server endpoint authenticates staff roles before using the Resend API. Sending remains disabled until those values are configured. See [Resend's email API](https://resend.com/features/email-api) for sender setup.

Phase 2 calculation tests cover seasonal/weekend rate selection, refund tiers, cash reconciliation, GST split, and order status transitions. Apply both migrations to a disposable Supabase project and exercise booking/check-in/check-out and role RLS manually before using live guest data. Room creation and booking workflows rely on Supabase being configured.

Cancellation thresholds are stored in `settings.cancellation_rules` (`full_refund_days`, `partial_refund_days`, `partial_refund_percent`, and `late_refund_percent`) and can be changed by an owner or manager in Supabase. The system calculates the refundable amount and records it in the cancellation reason; the refund itself is a manual payment action because ServeFlow does not connect to a payment gateway. Email delivery also requires a configured Resend key and sender domain.

## Phase 3: inventory, workforce and guest operations

Apply `supabase/migrations/202610260003_inventory_staff_guests_reports.sql` after the Phase 2 migration, then run the updated `supabase/seed.sql`. Inventory uses stock units and dated batches; serving a recipe deducts the oldest unexpired lots first (FEFO), tracks wastage, records supplier price history, and blocks dishes whose key ingredients run out. The Inventory, Recipes, and Suppliers screens cover stock, recipe costs/margins, purchase orders, receiving, and alerts.

Staff can record attendance and view shifts; managers/accountants can schedule shifts, calculate payroll from attendance and role rates, and distribute tip pools by hours worked. Guest profiles include preferences, visit counts, loyalty points and coupons. Credit accounts keep a charge/payment ledger. Managers review guest feedback; feedback links are created on bill payment and booking checkout and submitted at `/{locale}/feedback/{token}`. Reports support date ranges and CSV download; use the browser print dialog to save a PDF.

Phase 3 tables have role-based RLS and row audit triggers. The `report_summary` RPC limits access to owner, manager, and accountant roles. Inventory and stock consumption are database-triggered. Use a disposable Supabase project to apply the full migration chain and validate role policies, stock deduction, receiving, payroll, guest billing and feedback links before production. CSV exports are generated in the browser; PDF export uses print-to-PDF. Configure unit conversions for each recipe unit and keep recipe quantities in the selected ingredient unit unless the matching conversion is seeded.

## Public menu and online orders

The public guest site is available at `/{locale}` (for example, `/en`, `/ml`, or `/ta`). It displays available dishes and accepts pickup orders without requiring a guest account or table QR. Orders are recorded in the kitchen queue with the guest's contact details in the order notes. Owners and managers sign in at `/{locale}/dashboard`; in **Menu** they can add and edit dishes, multilingual names, descriptions, prices, GST, categories, and availability. Stock-blocked dishes remain hidden until key ingredients are replenished. Apply `supabase/migrations/202610280003_public_menu_orders.sql` after the existing migrations to enable public menu reading and ordering.


## Automatic order bills

Each waiter table order and public online order automatically gets a single GST bill with item snapshots and an invoice number. The **Billing** screen shows items, CGST/SGST, payments and the remaining balance; authorized staff can record full or partial cash, UPI or card payments. Room-service orders linked to a booking are added to the guest folio at check-out instead of creating a second bill. Apply 202610280004_automatic_order_billing_profile_access.sql after the earlier migrations; it also grants signed-in users a self-only staff-profile lookup used during sign-in.

`202610290004_reliable_staff_order_creation.sql` validates waiter orders in a restricted security-definer RPC and keeps order, bill, and table updates atomic. `202610290005_fix_sensitive_change_trigger_record_fields.sql` separates row-shape-specific trigger checks so bill updates do not attempt to read menu-item-only fields. `202610290006_harden_inventory_billing_operations.sql` makes wastage, purchase-order receiving/creation, payroll calculation, and tip distribution atomic, validates stock and bill state before applying coupons, and returns clear errors instead of partial success.

Waiters can add tables with a name/code, section and capacity from **Floor → Add table**. Use **Floor → Add section** to create additional sections. If no active section exists yet, **Add table** prompts the waiter to create the first section inline before adding the table. Chefs can add menu categories and dishes from **Menu**; owners/managers retain dish editing and availability controls. Apply `202610290001_staff_table_and_chef_menu_access.sql`, `202610290002_waiter_section_setup.sql`, and `202610290003_chef_menu_category_create.sql` to enable these insert permissions and audit table, section, and category changes.

## Staff task raising

Every staff role can open **Tasks → Add task** to raise a general team request, a table task, or (for owner, manager, housekeeping, and front desk) a room task. Tasks begin unassigned and raised; a staff member accepts to take ownership, then completes it. Housekeeping room-cleaning tasks can mark the selected room clean on completion. Task changes are recorded by the existing audit trigger. Apply `supabase/migrations/202610290007_staff_task_creation.sql` after `202610290006_harden_inventory_billing_operations.sql` to enable task creation and workflow updates for all staff roles.

Owners and managers can use the in-app **Settings** section to change discount approval limits, booking cancellation refund rules, inventory alert thresholds, and the GSTIN used on room folio invoices. These values are stored in the settings table and audited. Apply `supabase/migrations/202610290008_owner_settings_portal.sql` after migration 007. Provider account ownership, domains, hosting, provider billing, account recovery, and secret API keys remain provider-level controls; do not store provider credentials in the restaurant settings table.
