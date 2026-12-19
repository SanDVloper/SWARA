-- ============================================================================
-- SWARA (Switch for All Product Era) — Supabase Database Schema (V1)
-- Task: T02 | Jalankan di Supabase Dashboard -> SQL Editor -> New Query
-- ============================================================================

create extension if not exists "pgcrypto";

-- ============================================================================
-- 1. TABEL UTAMA (6 TABEL)
-- ============================================================================

-- 1.1 PROFILES (Data sensitif dilindungi RLS; data publik lewat view public_profiles)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  role text not null default 'user' check (role in ('user', 'admin')),
  birth_date date,
  is_under_17 boolean not null default false,
  full_address text,
  phone text,
  city_label text not null default 'Singaraja, Buleleng',
  lat double precision,
  lng double precision,
  kyc_status text not null default 'unverified'
    check (kyc_status in ('unverified', 'pending', 'verified', 'rejected')),
  kyc_doc_type text check (kyc_doc_type in ('ktp', 'kartu_pelajar')),
  kyc_doc_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 1.2 ITEMS (Etalase Barang + Validation Survey per Kategori + Klasifikasi Logistik Otomatis)
create table if not exists public.items (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  description text not null default '',
  category text not null check (category in ('fashion', 'elektronik', 'rumah_tangga', 'hobi')),
  transaction_modes text[] not null default array['barter']::text[],
  estimated_value integer not null check (estimated_value >= 0),
  weight_kg numeric(6,2) not null default 1.0 check (weight_kg > 0),
  is_bulky boolean not null default false,
  logistics_type text not null default 'ekspedisi' check (logistics_type in ('ekspedisi', 'cod')),
  survey_answers jsonb not null default '{}'::jsonb,
  survey_score integer not null default 0 check (survey_score between 0 and 100),
  minus_note text not null default '',
  photo_urls text[] not null default array[]::text[],
  city_label text not null default 'Singaraja, Buleleng',
  lat double precision,
  lng double precision,
  status text not null default 'available'
    check (status in ('available', 'reserved', 'completed', 'hidden')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 1.3 OFFERS (Beli / Barter / Tukar Tambah + Escrow + Batas Waktu Otomatis)
create table if not exists public.offers (
  id uuid primary key default gen_random_uuid(),
  type text not null check (type in ('beli', 'barter', 'tukar_tambah')),
  proposer_id uuid not null references public.profiles(id) on delete cascade,
  target_owner_id uuid not null references public.profiles(id) on delete cascade,
  target_item_id uuid not null references public.items(id) on delete cascade,
  offered_item_id uuid references public.items(id) on delete set null,
  cash_topup integer not null default 0 check (cash_topup >= 0),
  value_gap_percent numeric(6,2) not null default 0,
  logistics_type text not null default 'ekspedisi' check (logistics_type in ('ekspedisi', 'cod')),
  status text not null default 'pending' check (status in (
    'pending',
    'accepted',
    'rejected',
    'cancelled_reserved',
    'in_escrow',
    'shipped',
    'completed',
    'disputed',
    'auto_cancelled',
    'auto_completed'
  )),
  proposer_deposit integer not null default 0 check (proposer_deposit >= 0),
  proposer_paid boolean not null default false,
  target_deposit integer not null default 0 check (target_deposit >= 0),
  target_paid boolean not null default false,
  payment_method text check (payment_method in ('qris', 'ovo', 'transfer')),
  auto_cancel_at timestamptz,
  auto_complete_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint offers_no_self_offer check (proposer_id <> target_owner_id)
);

-- 1.4 DISPUTES (Komplain & Resolusi Sengketa oleh Admin Escrow)
create table if not exists public.disputes (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid not null references public.offers(id) on delete cascade,
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reason text not null,
  evidence_photo_url text,
  status text not null default 'open'
    check (status in ('open', 'resolved_refund', 'resolved_release')),
  admin_note text,
  resolved_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  resolved_at timestamptz
);

-- 1.5 MESSAGES (Chat Negosiasi Realtime & Log Simulasi Telepon)
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  offer_id uuid not null references public.offers(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  receiver_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  message_type text not null default 'text'
    check (message_type in ('text', 'offer_card', 'call_log')),
  created_at timestamptz not null default now()
);

-- 1.6 NOTIFICATIONS (Notifikasi Chat, Penawaran, Reserved, Escrow, Sengketa & KYC)
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  body text not null,
  type text not null check (type in ('chat', 'offer', 'reserved', 'escrow', 'dispute', 'kyc')),
  related_id uuid,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

-- ============================================================================
-- 2. INDEX PERFORMA
-- ============================================================================
create index if not exists idx_items_status_category on public.items(status, category);
create index if not exists idx_items_owner on public.items(owner_id);
create index if not exists idx_offers_target_item on public.offers(target_item_id, status);
create index if not exists idx_offers_offered_item on public.offers(offered_item_id, status);
create index if not exists idx_offers_participants on public.offers(proposer_id, target_owner_id);
create index if not exists idx_messages_offer_created on public.messages(offer_id, created_at);
create index if not exists idx_notifications_user_read on public.notifications(user_id, is_read, created_at desc);

-- ============================================================================
-- 3. FUNGSI HELPER & TRIGGERS OTOMATIS
-- ============================================================================

-- Helper anti-rekursi untuk cek role Admin pada RLS
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

-- Trigger: Hitung otomatis status usia < 17 tahun & updated_at pada profiles
create or replace function public.handle_profile_before_write()
returns trigger
language plpgsql
as $$
begin
  if new.birth_date is not null then
    new.is_under_17 := (age(current_date, new.birth_date) < interval '17 years');
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_before_write on public.profiles;
create trigger trg_profiles_before_write
before insert or update on public.profiles
for each row execute function public.handle_profile_before_write();

-- Trigger: Otomatis buat baris public.profiles ketika user mendaftar di auth.users
create or replace function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_birth_date date;
begin
  begin
    v_birth_date := nullif(new.raw_user_meta_data ->> 'birth_date', '')::date;
  exception when others then
    v_birth_date := null;
  end;

  insert into public.profiles (id, full_name, birth_date, city_label)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data ->> 'full_name', ''), split_part(new.email, '@', 1)),
    v_birth_date,
    coalesce(nullif(new.raw_user_meta_data ->> 'city_label', ''), 'Singaraja, Buleleng')
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function public.handle_new_auth_user();

-- Trigger: Klasifikasi otomatis logistik Ekspedisi vs COD (berat > 5 kg atau bulky -> COD)
create or replace function public.handle_item_before_write()
returns trigger
language plpgsql
as $$
begin
  if new.weight_kg > 5 or new.is_bulky = true then
    new.logistics_type := 'cod';
  else
    new.logistics_type := 'ekspedisi';
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_items_before_write on public.items;
create trigger trg_items_before_write
before insert or update on public.items
for each row execute function public.handle_item_before_write();

-- ============================================================================
-- 4. VIEW PUBLIK PRIVASI (Menyembunyikan TTL, alamat lengkap, no. HP & dokumen KYC)
-- ============================================================================
create or replace view public.public_profiles as
select
  id,
  full_name,
  city_label,
  kyc_status,
  created_at
from public.profiles;

grant select on public.public_profiles to authenticated, anon;

-- ============================================================================
-- 5. RPC ATOMIK (PENGUNCIAN RESERVED, SENGKETA ADMIN & AUTO-CANCEL/COMPLETE)
-- ============================================================================

-- 5.1 Setujui penawaran -> Kunci barang jadi reserved -> Batalkan penawaran ganda lain + notifikasi
create or replace function public.accept_offer(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_offer public.offers%rowtype;
  v_target_status text;
  v_offered_status text;
  v_cancelled record;
  v_cancelled_count integer := 0;
begin
  select * into v_offer from public.offers where id = p_offer_id for update;
  if not found then
    raise exception 'Penawaran tidak ditemukan.';
  end if;

  if v_offer.target_owner_id <> auth.uid() then
    raise exception 'Hanya pemilik barang target yang dapat menyetujui penawaran ini.';
  end if;

  if v_offer.status <> 'pending' then
    raise exception 'Penawaran tidak lagi berstatus pending.';
  end if;

  select status into v_target_status from public.items where id = v_offer.target_item_id for update;
  if v_target_status <> 'available' then
    raise exception 'Barang target sudah tidak tersedia (reserved/selesai).';
  end if;

  if v_offer.offered_item_id is not null then
    select status into v_offered_status from public.items where id = v_offer.offered_item_id for update;
    if v_offered_status <> 'available' then
      raise exception 'Barang yang diajukan untuk barter sudah berstatus reserved/selesai.';
    end if;
  end if;

  -- 1. Kunci barang menjadi reserved
  update public.items
  set status = 'reserved', updated_at = now()
  where id = v_offer.target_item_id
     or (v_offer.offered_item_id is not null and id = v_offer.offered_item_id);

  -- 2. Setujui penawaran ini (auto-cancel 48 jam jika belum lanjut proses)
  update public.offers
  set status = 'accepted',
      auto_cancel_at = now() + interval '48 hours',
      updated_at = now()
  where id = p_offer_id;

  -- 3. Kirim notifikasi ke pengaju yang disetujui
  insert into public.notifications (user_id, title, body, type, related_id)
  values (
    v_offer.proposer_id,
    'Penawaran Disetujui!',
    'Penawaranmu telah disetujui dan barang kini terkunci (reserved). Segera lanjutkan proses transaksi.',
    'offer',
    v_offer.id
  );

  -- 4. Batalkan semua penawaran ganda lain yang melibatkan barang tersebut & kirim notifikasi
  for v_cancelled in
    update public.offers
    set status = 'cancelled_reserved',
        updated_at = now()
    where id <> p_offer_id
      and status = 'pending'
      and (
        target_item_id = v_offer.target_item_id
        or offered_item_id = v_offer.target_item_id
        or (v_offer.offered_item_id is not null and (
          target_item_id = v_offer.offered_item_id
          or offered_item_id = v_offer.offered_item_id
        ))
      )
    returning id, proposer_id
  loop
    v_cancelled_count := v_cancelled_count + 1;
    insert into public.notifications (user_id, title, body, type, related_id)
    values (
      v_cancelled.proposer_id,
      'Barang Sudah Reserved',
      'Maaf, barang pada penawaranmu telah disetujui untuk penawaran lain dan kini berstatus reserved.',
      'reserved',
      v_cancelled.id
    );
  end loop;

  return jsonb_build_object(
    'offer_id', p_offer_id,
    'status', 'accepted',
    'cancelled_competing_offers', v_cancelled_count
  );
end;
$$;

-- 5.2 Putusan sengketa oleh Admin Escrow (refund atau release_escrow)
create or replace function public.resolve_dispute(
  p_dispute_id uuid,
  p_resolution text,
  p_admin_note text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_dispute public.disputes%rowtype;
  v_offer public.offers%rowtype;
begin
  if not public.is_admin() then
    raise exception 'Hanya Admin Escrow yang berwenang memutus sengketa.';
  end if;

  if p_resolution not in ('resolved_refund', 'resolved_release') then
    raise exception 'Resolusi tidak valid. Gunakan resolved_refund atau resolved_release.';
  end if;

  select * into v_dispute from public.disputes where id = p_dispute_id for update;
  if not found or v_dispute.status <> 'open' then
    raise exception 'Sengketa tidak ditemukan atau sudah diputus.';
  end if;

  select * into v_offer from public.offers where id = v_dispute.offer_id for update;

  update public.disputes
  set status = p_resolution,
      admin_note = coalesce(p_admin_note, ''),
      resolved_by = auth.uid(),
      resolved_at = now()
  where id = p_dispute_id;

  if p_resolution = 'resolved_refund' then
    update public.offers set status = 'auto_cancelled', updated_at = now() where id = v_offer.id;
    update public.items set status = 'available', updated_at = now()
    where id = v_offer.target_item_id or (v_offer.offered_item_id is not null and id = v_offer.offered_item_id);
  else
    update public.offers set status = 'completed', updated_at = now() where id = v_offer.id;
    update public.items set status = 'completed', updated_at = now()
    where id = v_offer.target_item_id or (v_offer.offered_item_id is not null and id = v_offer.offered_item_id);
  end if;

  insert into public.notifications (user_id, title, body, type, related_id)
  values
    (v_offer.proposer_id, 'Putusan Sengketa Admin Escrow', coalesce(nullif(p_admin_note, ''), 'Sengketa telah diputus: ' || p_resolution), 'dispute', v_offer.id),
    (v_offer.target_owner_id, 'Putusan Sengketa Admin Escrow', coalesce(nullif(p_admin_note, ''), 'Sengketa telah diputus: ' || p_resolution), 'dispute', v_offer.id);

  return jsonb_build_object('dispute_id', p_dispute_id, 'resolution', p_resolution);
end;
$$;

-- 5.3 Pemrosesan batas waktu otomatis (auto-cancel 48 jam & auto-complete 72 jam)
create or replace function public.process_expired_offers()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_rec record;
  v_cancelled int := 0;
  v_completed int := 0;
begin
  for v_rec in
    update public.offers
    set status = 'auto_cancelled', updated_at = now()
    where status in ('accepted', 'in_escrow')
      and auto_cancel_at is not null
      and auto_cancel_at <= now()
    returning id, proposer_id, target_owner_id, target_item_id, offered_item_id
  loop
    v_cancelled := v_cancelled + 1;
    update public.items set status = 'available', updated_at = now()
    where id = v_rec.target_item_id or (v_rec.offered_item_id is not null and id = v_rec.offered_item_id);
  end loop;

  for v_rec in
    update public.offers
    set status = 'auto_completed', updated_at = now()
    where status = 'shipped'
      and auto_complete_at is not null
      and auto_complete_at <= now()
    returning id, proposer_id, target_owner_id, target_item_id, offered_item_id
  loop
    v_completed := v_completed + 1;
    update public.items set status = 'completed', updated_at = now()
    where id = v_rec.target_item_id or (v_rec.offered_item_id is not null and id = v_rec.offered_item_id);
  end loop;

  return jsonb_build_object('auto_cancelled', v_cancelled, 'auto_completed', v_completed);
end;
$$;

-- RPC 4: Penyelesaian Transaksi Escrow / COD secara Atomik (SECURITY DEFINER)
-- Memastikan status `offers` dan `items` (target & barang tukar) sama-sama
-- berubah ke `completed` ("Terjual") tanpa terblokir RLS `status <> 'reserved'`.
create or replace function public.complete_offer_transaction(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_offer public.offers%rowtype;
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Pengguna belum login.';
  end if;

  select * into v_offer from public.offers where id = p_offer_id for update;
  if not found then
    raise exception 'Transaksi tidak ditemukan.';
  end if;

  if v_offer.proposer_id <> v_uid
     and v_offer.target_owner_id <> v_uid
     and not public.is_admin() then
    raise exception 'Hanya peserta transaksi yang berhak menyelesaikan transaksi ini.';
  end if;

  if v_offer.logistics_type = 'cod' then
    if v_offer.status not in ('accepted', 'shipped') then
      raise exception 'Transaksi COD hanya dapat diselesaikan dari status Reserved/Disetujui.';
    end if;
  else
    if v_offer.status <> 'shipped' then
      raise exception 'Transaksi Escrow hanya dapat diselesaikan setelah barang dikirim.';
    end if;
    if v_offer.type = 'beli'
       and v_offer.proposer_id <> v_uid
       and not public.is_admin() then
      raise exception 'Hanya pembeli yang dapat mengonfirmasi barang diterima untuk mencairkan Escrow.';
    end if;
  end if;

  update public.offers
  set status = 'completed',
      auto_cancel_at = null,
      auto_complete_at = null,
      updated_at = now()
  where id = v_offer.id;

  update public.items
  set status = 'completed',
      updated_at = now()
  where id = v_offer.target_item_id
     or (v_offer.offered_item_id is not null and id = v_offer.offered_item_id);

  return jsonb_build_object(
    'offer_id', v_offer.id,
    'status', 'completed',
    'target_item_id', v_offer.target_item_id,
    'offered_item_id', v_offer.offered_item_id
  );
end;
$$;

grant execute on function public.complete_offer_transaction(uuid) to authenticated;

-- RPC 5: Pembatalan Transaksi Aktif secara Atomik (SECURITY DEFINER)
-- Memastikan barang yang terkunci `reserved` kembali menjadi `available`
-- tanpa terblokir RLS `items_update_own_or_admin` (`status <> 'reserved'`).
create or replace function public.cancel_offer_transaction(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_offer public.offers%rowtype;
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Pengguna belum login.';
  end if;

  select * into v_offer from public.offers where id = p_offer_id for update;
  if not found then
    raise exception 'Transaksi tidak ditemukan.';
  end if;

  if v_offer.proposer_id <> v_uid
     and v_offer.target_owner_id <> v_uid
     and not public.is_admin() then
    raise exception 'Hanya peserta transaksi yang berhak membatalkan transaksi ini.';
  end if;

  if not (
    v_offer.status = 'accepted'
    or (v_offer.logistics_type = 'ekspedisi' and v_offer.status = 'in_escrow')
  ) then
    raise exception 'Transaksi yang sudah dikirim atau selesai tidak dapat dibatalkan langsung.';
  end if;

  update public.offers
  set status = 'auto_cancelled',
      auto_cancel_at = null,
      auto_complete_at = null,
      updated_at = now()
  where id = v_offer.id;

  update public.items
  set status = 'available',
      updated_at = now()
  where (id = v_offer.target_item_id
         or (v_offer.offered_item_id is not null and id = v_offer.offered_item_id))
    and status = 'reserved';

  return jsonb_build_object(
    'offer_id', v_offer.id,
    'status', 'auto_cancelled'
  );
end;
$$;

grant execute on function public.cancel_offer_transaction(uuid) to authenticated;

-- ============================================================================
-- 6. ROW LEVEL SECURITY (RLS) SEMUA TABEL
-- ============================================================================
alter table public.profiles enable row level security;
alter table public.items enable row level security;
alter table public.offers enable row level security;
alter table public.disputes enable row level security;
alter table public.messages enable row level security;
alter table public.notifications enable row level security;

-- PROFILES: Data sensitif hanya dapat dilihat pemilik sendiri atau admin
drop policy if exists "profiles_select_own_or_admin" on public.profiles;
create policy "profiles_select_own_or_admin" on public.profiles
  for select using (auth.uid() = id or public.is_admin());

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert with check (auth.uid() = id);

drop policy if exists "profiles_update_own_or_admin" on public.profiles;
create policy "profiles_update_own_or_admin" on public.profiles
  for update using (auth.uid() = id or public.is_admin());

-- ITEMS: Publik melihat barang aktif; pemilik, peserta transaksi terkait & admin melihat miliknya/semua
drop policy if exists "items_select_visible" on public.items;
create policy "items_select_visible" on public.items
  for select using (
    status in ('available', 'reserved')
    or owner_id = auth.uid()
    or public.is_admin()
    or exists (
      select 1
      from public.offers o
      where (o.target_item_id = items.id or o.offered_item_id = items.id)
        and (o.proposer_id = auth.uid() or o.target_owner_id = auth.uid())
    )
  );

drop policy if exists "items_insert_own" on public.items;
create policy "items_insert_own" on public.items
  for insert with check (owner_id = auth.uid());

drop policy if exists "items_update_own_or_admin" on public.items;
create policy "items_update_own_or_admin" on public.items
  for update using (
    (owner_id = auth.uid() and status <> 'reserved')
    or public.is_admin()
  );

drop policy if exists "items_delete_own_available" on public.items;
create policy "items_delete_own_available" on public.items
  for delete using (
    (owner_id = auth.uid() and status = 'available')
    or public.is_admin()
  );

-- OFFERS: Hanya pengaju, pemilik target, atau admin
drop policy if exists "offers_select_participant_or_admin" on public.offers;
create policy "offers_select_participant_or_admin" on public.offers
  for select using (
    proposer_id = auth.uid()
    or target_owner_id = auth.uid()
    or public.is_admin()
  );

drop policy if exists "offers_insert_proposer" on public.offers;
create policy "offers_insert_proposer" on public.offers
  for insert with check (proposer_id = auth.uid());

drop policy if exists "offers_update_participant_or_admin" on public.offers;
create policy "offers_update_participant_or_admin" on public.offers
  for update using (
    proposer_id = auth.uid()
    or target_owner_id = auth.uid()
    or public.is_admin()
  );

-- DISPUTES: Peserta transaksi terkait & admin
drop policy if exists "disputes_select_related_or_admin" on public.disputes;
create policy "disputes_select_related_or_admin" on public.disputes
  for select using (
    reporter_id = auth.uid()
    or public.is_admin()
    or exists (
      select 1 from public.offers o
      where o.id = disputes.offer_id
        and (o.proposer_id = auth.uid() or o.target_owner_id = auth.uid())
    )
  );

drop policy if exists "disputes_insert_reporter" on public.disputes;
create policy "disputes_insert_reporter" on public.disputes
  for insert with check (reporter_id = auth.uid());

drop policy if exists "disputes_update_admin_only" on public.disputes;
create policy "disputes_update_admin_only" on public.disputes
  for update using (public.is_admin());

-- MESSAGES: Pengirim & penerima saja
drop policy if exists "messages_select_participants" on public.messages;
create policy "messages_select_participants" on public.messages
  for select using (sender_id = auth.uid() or receiver_id = auth.uid() or public.is_admin());

drop policy if exists "messages_insert_sender" on public.messages;
create policy "messages_insert_sender" on public.messages
  for insert with check (sender_id = auth.uid());

-- NOTIFICATIONS: Pemilik notifikasi & insert dari user terautentikasi
drop policy if exists "notifications_select_own" on public.notifications;
create policy "notifications_select_own" on public.notifications
  for select using (user_id = auth.uid());

drop policy if exists "notifications_insert_authenticated" on public.notifications;
create policy "notifications_insert_authenticated" on public.notifications
  for insert with check (auth.uid() is not null);

drop policy if exists "notifications_update_own" on public.notifications;
create policy "notifications_update_own" on public.notifications
  for update using (user_id = auth.uid());

-- ============================================================================
-- 7. STORAGE BUCKETS & POLICIES (item-photos publik, kyc-docs privat)
-- ============================================================================
insert into storage.buckets (id, name, public)
values ('item-photos', 'item-photos', true)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('kyc-docs', 'kyc-docs', false)
on conflict (id) do nothing;

-- item-photos: publik boleh baca, user terautentikasi unggah ke foldernya sendiri (<uid>/...)
drop policy if exists "item_photos_public_read" on storage.objects;
create policy "item_photos_public_read" on storage.objects
  for select using (bucket_id = 'item-photos');

drop policy if exists "item_photos_owner_insert" on storage.objects;
create policy "item_photos_owner_insert" on storage.objects
  for insert with check (
    bucket_id = 'item-photos'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "item_photos_owner_update" on storage.objects;
create policy "item_photos_owner_update" on storage.objects
  for update using (
    bucket_id = 'item-photos'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "item_photos_owner_delete" on storage.objects;
create policy "item_photos_owner_delete" on storage.objects
  for delete using (
    bucket_id = 'item-photos'
    and (auth.uid()::text = (storage.foldername(name))[1] or public.is_admin())
  );

-- kyc-docs: PRIVAT — hanya pemilik folder & Admin Escrow yang bisa baca
drop policy if exists "kyc_docs_owner_or_admin_read" on storage.objects;
create policy "kyc_docs_owner_or_admin_read" on storage.objects
  for select using (
    bucket_id = 'kyc-docs'
    and (auth.uid()::text = (storage.foldername(name))[1] or public.is_admin())
  );

drop policy if exists "kyc_docs_owner_insert" on storage.objects;
create policy "kyc_docs_owner_insert" on storage.objects
  for insert with check (
    bucket_id = 'kyc-docs'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

-- ============================================================================
-- 8. AKTIFKAN SUPABASE REALTIME UNTUK CHAT, NOTIFIKASI & PENAWARAN
-- ============================================================================
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and tablename = 'offers'
  ) then
    alter publication supabase_realtime add table public.offers;
  end if;
end $$;
