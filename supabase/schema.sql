-- =============================================================================
-- Dokumentasi Skema Supabase RantauKas v1.1.0
-- Mencakup: profiles, user_settings, transactions, triggers, RLS, & Storage
-- =============================================================================

-- 1. Tabel Profil Pengguna (`public.profiles`)
create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  username text not null check (char_length(btrim(username)) between 2 and 40),
  avatar_url text,
  avatar_path text,
  profile_updated_at timestamptz
);

alter table public.profiles enable row level security;

create policy "Pengguna dapat melihat profilnya sendiri"
  on public.profiles for select
  using (auth.uid() = user_id);

create policy "Pengguna dapat membuat profilnya sendiri"
  on public.profiles for insert
  with check (auth.uid() = user_id);

create policy "Pengguna dapat memperbarui profilnya sendiri"
  on public.profiles for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Trigger pembatasan edit profil maksimal 1x setiap 7 hari
create or replace function public.enforce_profile_edit_cooldown()
returns trigger
language plpgsql
as $$
begin
  if old.profile_updated_at is not null
     and now() < (old.profile_updated_at + interval '7 days') then
    raise exception 'Profil hanya dapat diubah setiap 7 hari sekali.';
  end if;
  new.profile_updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_edit_cooldown on public.profiles;
create trigger trg_profiles_edit_cooldown
  before update on public.profiles
  for each row
  execute function public.enforce_profile_edit_cooldown();

-- 2. Tabel Pengaturan Siklus & Pengingat (`public.user_settings`)
create table if not exists public.user_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  billing_cycle_day int not null default 1 check (billing_cycle_day between 1 and 28),
  reminder_hour int not null default 19 check (reminder_hour between 0 and 23),
  updated_at timestamptz not null default now()
);

alter table public.user_settings enable row level security;

create policy "Pengguna mengelola pengaturannya sendiri"
  on public.user_settings for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Trigger auto-create `profiles` & `user_settings` saat registrasi akun baru
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_username text;
begin
  v_username := coalesce(
    nullif(btrim(new.raw_user_meta_data ->> 'username'), ''),
    split_part(coalesce(new.email, 'Pengguna'), '@', 1)
  );

  insert into public.profiles (user_id, username)
  values (new.id, left(v_username, 40))
  on conflict (user_id) do nothing;

  insert into public.user_settings (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();

-- 3. Tabel Transaksi (`public.transactions`)
create table if not exists public.transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null check (type in ('income', 'expense')),
  category text not null,
  amount bigint not null check (amount > 0),
  transaction_date date not null default current_date,
  note text,
  receipt_url text,
  created_at timestamptz not null default now()
);

create index if not exists idx_transactions_user_date
  on public.transactions (user_id, transaction_date desc);

alter table public.transactions enable row level security;

create policy "Pengguna mengelola transaksinya sendiri"
  on public.transactions for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- 4. Supabase Storage Buckets (`receipts` dan `avatars`)
insert into storage.buckets (id, name, public)
values
  ('receipts', 'receipts', false),
  ('avatars', 'avatars', true)
on conflict (id) do nothing;

create policy "Akses objek struk milik sendiri"
  on storage.objects for all
  using (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'receipts'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "Publik atau pengguna melihat avatar"
  on storage.objects for select
  using (bucket_id = 'avatars');

create policy "Pengguna mengelola avatar di foldernya sendiri"
  on storage.objects for all
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
