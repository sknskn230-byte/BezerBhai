-- BezerBhai Supabase starter schema
-- Apply only after connecting the owner's Supabase project.
-- Never put service-role keys in browser code or this public repository.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  role text not null default 'customer' check (role in ('customer','seller','admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.vendors (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  store_name text not null,
  status text not null default 'pending' check (status in ('pending','approved','suspended')),
  created_at timestamptz not null default now(),
  unique(owner_id)
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references public.vendors(id) on delete cascade,
  name text not null,
  description text,
  category text not null,
  price_bdt integer not null check (price_bdt >= 0),
  stock integer not null default 0 check (stock >= 0),
  image_url text,
  status text not null default 'draft' check (status in ('draft','active','archived')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references auth.users(id),
  status text not null default 'pending' check (status in ('pending','confirmed','processing','shipped','delivered','cancelled','refunded')),
  subtotal_bdt integer not null check (subtotal_bdt >= 0),
  delivery_fee_bdt integer not null default 0 check (delivery_fee_bdt >= 0),
  total_bdt integer not null check (total_bdt >= 0),
  delivery_name text not null,
  delivery_phone text not null,
  delivery_address text not null,
  payment_method text not null default 'cod' check (payment_method in ('cod','gateway')),
  payment_status text not null default 'unpaid' check (payment_status in ('unpaid','pending','paid','failed','refunded')),
  created_at timestamptz not null default now()
);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid not null references public.products(id),
  vendor_id uuid not null references public.vendors(id),
  product_name text not null,
  unit_price_bdt integer not null check (unit_price_bdt >= 0),
  quantity integer not null check (quantity > 0)
);

create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  rating integer not null check (rating between 1 and 5),
  review_text text,
  created_at timestamptz not null default now(),
  unique(product_id, customer_id)
);

create index if not exists products_category_status_idx on public.products(category,status);
create index if not exists products_vendor_idx on public.products(vendor_id);
create index if not exists orders_customer_created_idx on public.orders(customer_id,created_at desc);
create index if not exists order_items_vendor_idx on public.order_items(vendor_id);

alter table public.profiles enable row level security;
alter table public.vendors enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.reviews enable row level security;

-- Profiles: a user may read and edit only their own non-role profile fields.
create policy "profile owner read" on public.profiles for select to authenticated using (id = auth.uid());
create policy "profile owner insert" on public.profiles for insert to authenticated with check (id = auth.uid() and role = 'customer');
create policy "profile owner update" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid() and role = 'customer');

-- Vendors: owners can create/read their own applications; only admins approve them.
create policy "vendor owner read" on public.vendors for select to authenticated using (owner_id = auth.uid());
create policy "vendor owner apply" on public.vendors for insert to authenticated with check (owner_id = auth.uid() and status = 'pending');
create policy "vendor owner update pending" on public.vendors for update to authenticated using (owner_id = auth.uid() and status = 'pending') with check (owner_id = auth.uid() and status = 'pending');

-- Public storefront reads active listings; approved sellers manage only their own listings.
create policy "active products public read" on public.products for select using (status = 'active');
create policy "seller products read own" on public.products for select to authenticated using (
  exists (select 1 from public.vendors v where v.id = vendor_id and v.owner_id = auth.uid())
);
create policy "approved seller insert products" on public.products for insert to authenticated with check (
  exists (select 1 from public.vendors v where v.id = vendor_id and v.owner_id = auth.uid() and v.status = 'approved')
);
create policy "approved seller update products" on public.products for update to authenticated using (
  exists (select 1 from public.vendors v where v.id = vendor_id and v.owner_id = auth.uid() and v.status = 'approved')
) with check (
  exists (select 1 from public.vendors v where v.id = vendor_id and v.owner_id = auth.uid() and v.status = 'approved')
);
create policy "approved seller delete products" on public.products for delete to authenticated using (
  exists (select 1 from public.vendors v where v.id = vendor_id and v.owner_id = auth.uid() and v.status = 'approved')
);

-- Orders are created and payment/status updates handled by a trusted server function.
create policy "customer read own orders" on public.orders for select to authenticated using (customer_id = auth.uid());
create policy "customer read own order items" on public.order_items for select to authenticated using (
  exists (select 1 from public.orders o where o.id = order_id and o.customer_id = auth.uid())
);
create policy "seller read own order items" on public.order_items for select to authenticated using (
  exists (select 1 from public.vendors v where v.id = vendor_id and v.owner_id = auth.uid() and v.status = 'approved')
);

create policy "public read reviews" on public.reviews for select using (true);
create policy "customer add review" on public.reviews for insert to authenticated with check (customer_id = auth.uid());

-- Important production notes:
-- 1. Create/update orders only from a server-side Edge Function after validating stock and prices.
-- 2. Keep gateway secrets in Supabase Edge Function secrets, never in HTML/JS.
-- 3. Verify gateway webhooks server-side before setting payment_status='paid'.
-- 4. Restrict admin role assignment to the trusted project owner using SQL/service role only.
-- 5. Add address retention/deletion workflows and legal review before collecting live customer data.
