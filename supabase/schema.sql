-- Souq DZ production-minded starter schema for Supabase PostgreSQL.
-- Run once in Supabase SQL Editor. Never put service_role keys in the mobile app.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  phone text,
  wilaya text,
  commune text,
  account_type text not null default 'personal' check (account_type in ('personal','store')),
  avatar_url text,
  bio text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 4 and 120),
  description text not null default '' check (char_length(description) <= 5000),
  category text not null,
  price bigint not null check (price >= 0),
  is_negotiable boolean not null default false,
  wilaya text not null,
  commune text,
  image_urls text[] not null default '{}',
  status text not null default 'active' check (status in ('active','paused','sold','removed','pending_review')),
  views_count integer not null default 0 check (views_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists products_browse_idx on public.products(status, category, wilaya, created_at desc);
create index if not exists products_seller_idx on public.products(seller_id, created_at desc);
create index if not exists products_search_idx on public.products using gin (to_tsvector('simple', coalesce(title,'') || ' ' || coalesce(description,'')));

create table if not exists public.purchase_requests (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete restrict,
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  quantity integer not null default 1 check (quantity between 1 and 100),
  agreed_price bigint check (agreed_price >= 0),
  status text not null default 'pending' check (status in ('pending','accepted','rejected','cancelled','completed')),
  delivery_method text not null default 'meetup' check (delivery_method in ('meetup','delivery')),
  note text check (char_length(coalesce(note,'')) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (buyer_id <> seller_id)
);
create index if not exists purchase_requests_buyer_idx on public.purchase_requests(buyer_id, created_at desc);
create index if not exists purchase_requests_seller_idx on public.purchase_requests(seller_id, created_at desc);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  product_id uuid references public.products(id) on delete set null,
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique(product_id, buyer_id, seller_id),
  check (buyer_id <> seller_id)
);
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 4000),
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists messages_conversation_idx on public.messages(conversation_id, created_at);

create table if not exists public.favorites (
  user_id uuid not null references public.profiles(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id, product_id)
);
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  product_id uuid references public.products(id) on delete set null,
  reported_user_id uuid references public.profiles(id) on delete set null,
  reason text not null check (char_length(reason) between 3 and 500),
  status text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
  created_at timestamptz not null default now()
);
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text not null default '',
  data jsonb not null default '{}'::jsonb,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists notifications_user_idx on public.notifications(user_id, created_at desc);

-- Admin identities are assigned manually by the project owner in the SQL editor.
create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.set_updated_at()
returns trigger language plpgsql as $$ begin new.updated_at = now(); return new; end; $$;
 drop trigger if exists profiles_updated_at on public.profiles;
create trigger profiles_updated_at before update on public.profiles for each row execute function public.set_updated_at();
drop trigger if exists products_updated_at on public.products;
create trigger products_updated_at before update on public.products for each row execute function public.set_updated_at();
drop trigger if exists requests_updated_at on public.purchase_requests;
create trigger requests_updated_at before update on public.purchase_requests for each row execute function public.set_updated_at();

-- Prevent participants from changing order ownership or editing immutable order fields.
create or replace function public.guard_purchase_request_update()
returns trigger language plpgsql security invoker set search_path = public as $$
begin
  if new.product_id <> old.product_id or new.buyer_id <> old.buyer_id or new.seller_id <> old.seller_id
     or new.quantity <> old.quantity or new.agreed_price is distinct from old.agreed_price
     or new.delivery_method <> old.delivery_method or new.note is distinct from old.note then
    raise exception 'Order details cannot be changed after submission';
  end if;
  if auth.uid() = old.seller_id and new.status not in ('accepted','rejected','completed') then
    raise exception 'Seller cannot set this order status';
  elsif auth.uid() = old.buyer_id and new.status not in ('cancelled','completed') then
    raise exception 'Buyer cannot set this order status';
  elsif auth.uid() not in (old.buyer_id, old.seller_id) then
    raise exception 'Not an order participant';
  end if;
  return new;
end; $$;
drop trigger if exists purchase_request_guard on public.purchase_requests;
create trigger purchase_request_guard before update on public.purchase_requests for each row execute function public.guard_purchase_request_update();


-- Notify sellers when a buyer submits a purchase request.
create or replace function public.notify_new_purchase_request()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications(user_id, title, body, data)
  values (new.seller_id, 'طلب شراء جديد', 'لديك طلب جديد على أحد إعلاناتك.', jsonb_build_object('type','purchase_request','request_id',new.id,'product_id',new.product_id));
  return new;
end; $$;
drop trigger if exists purchase_request_notification on public.purchase_requests;
create trigger purchase_request_notification after insert on public.purchase_requests for each row execute function public.notify_new_purchase_request();

-- Notify the other participant when a message is sent.
create or replace function public.notify_new_message()
returns trigger language plpgsql security definer set search_path = public as $$
declare recipient uuid;
begin
  select case when c.buyer_id = new.sender_id then c.seller_id else c.buyer_id end
    into recipient from public.conversations c where c.id = new.conversation_id;
  if recipient is not null then
    insert into public.notifications(user_id, title, body, data)
    values (recipient, 'رسالة جديدة', left(new.body, 140), jsonb_build_object('type','message','conversation_id',new.conversation_id));
  end if;
  return new;
end; $$;
drop trigger if exists message_notification on public.messages;
create trigger message_notification after insert on public.messages for each row execute function public.notify_new_message();

-- Create a profile on signup; only public, non-sensitive fields are exposed via the view below.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, full_name) values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''))
  on conflict (id) do nothing;
  return new;
end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

create or replace view public.public_seller_profiles as
select id, full_name, wilaya, commune, account_type, avatar_url, bio, created_at
from public.profiles;

alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.purchase_requests enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.favorites enable row level security;
alter table public.reports enable row level security;
alter table public.notifications enable row level security;
alter table public.admin_users enable row level security;

-- Policies are dropped first so this script can be re-run safely.
do $$ declare p record; begin
  for p in select schemaname, tablename, policyname from pg_policies where schemaname='public' and tablename in ('profiles','products','purchase_requests','conversations','messages','favorites','reports','notifications','admin_users') loop
    execute format('drop policy if exists %I on %I.%I', p.policyname, p.schemaname, p.tablename);
  end loop;
end $$;

create policy "profile owner reads own profile" on public.profiles for select to authenticated using (auth.uid() = id);
create policy "profile owner creates own profile" on public.profiles for insert to authenticated with check (auth.uid() = id);
create policy "profile owner updates own profile" on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);
create policy "active products are public" on public.products for select using (status = 'active' or auth.uid() = seller_id or exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
create policy "signed in users create products" on public.products for insert to authenticated with check (auth.uid() = seller_id);
create policy "seller updates own products" on public.products for update to authenticated using (auth.uid() = seller_id or exists(select 1 from public.admin_users a where a.user_id=auth.uid())) with check (auth.uid() = seller_id or exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
create policy "seller deletes own products" on public.products for delete to authenticated using (auth.uid() = seller_id or exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
create policy "participants view requests" on public.purchase_requests for select to authenticated using (auth.uid() = buyer_id or auth.uid() = seller_id or exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
create policy "buyers create requests" on public.purchase_requests for insert to authenticated with check (auth.uid() = buyer_id and exists (select 1 from public.products p where p.id = product_id and p.seller_id = seller_id and p.status = 'active'));
create policy "participants update requests" on public.purchase_requests for update to authenticated using (auth.uid() = buyer_id or auth.uid() = seller_id or exists(select 1 from public.admin_users a where a.user_id=auth.uid())) with check (auth.uid() = buyer_id or auth.uid() = seller_id or exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
create policy "conversation participants view" on public.conversations for select to authenticated using (auth.uid() = buyer_id or auth.uid() = seller_id);
create policy "buyer starts conversation" on public.conversations for insert to authenticated with check (auth.uid() = buyer_id and exists(select 1 from public.products p where p.id=product_id and p.seller_id=seller_id));
create policy "participants view messages" on public.messages for select to authenticated using (exists (select 1 from public.conversations c where c.id = conversation_id and (c.buyer_id = auth.uid() or c.seller_id = auth.uid())));
create policy "participants send messages" on public.messages for insert to authenticated with check (auth.uid() = sender_id and exists (select 1 from public.conversations c where c.id = conversation_id and (c.buyer_id = auth.uid() or c.seller_id = auth.uid())));
create policy "users manage own favorites" on public.favorites for all to authenticated using (auth.uid()=user_id) with check (auth.uid()=user_id);
create policy "users create own reports" on public.reports for insert to authenticated with check (auth.uid()=reporter_id);
create policy "reporter and admins view reports" on public.reports for select to authenticated using (auth.uid()=reporter_id or exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
create policy "admins manage reports" on public.reports for update to authenticated using (exists(select 1 from public.admin_users a where a.user_id=auth.uid())) with check (exists(select 1 from public.admin_users a where a.user_id=auth.uid()));
create policy "users read own notifications" on public.notifications for select to authenticated using (auth.uid()=user_id);
create policy "users update own notifications" on public.notifications for update to authenticated using (auth.uid()=user_id) with check (auth.uid()=user_id);
create policy "admins read admin list" on public.admin_users for select to authenticated using (user_id=auth.uid());

-- Public product images. Storage policies limit writes to a folder named with the uploader's auth UID.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-images','product-images',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=true, file_size_limit=5242880, allowed_mime_types=array['image/jpeg','image/png','image/webp'];
drop policy if exists "Product images are public" on storage.objects;
drop policy if exists "Users upload own product images" on storage.objects;
drop policy if exists "Users update own product images" on storage.objects;
drop policy if exists "Users delete own product images" on storage.objects;
create policy "Product images are public" on storage.objects for select using (bucket_id='product-images');
create policy "Users upload own product images" on storage.objects for insert to authenticated with check (bucket_id='product-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users update own product images" on storage.objects for update to authenticated using (bucket_id='product-images' and (storage.foldername(name))[1]=auth.uid()::text) with check (bucket_id='product-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "Users delete own product images" on storage.objects for delete to authenticated using (bucket_id='product-images' and (storage.foldername(name))[1]=auth.uid()::text);

-- Enable Realtime for chat messages (ignore if already published).
do $$ begin
  alter publication supabase_realtime add table public.messages;
exception when duplicate_object then null; when undefined_object then null;
end $$;

-- After creating the first account, manually grant admin access to its UUID:
-- insert into public.admin_users(user_id) values ('YOUR-AUTH-USER-UUID');


grant select on public.public_seller_profiles to anon, authenticated;
