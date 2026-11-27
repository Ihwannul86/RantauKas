-- Dokumentasi referensi skema Supabase RantauKas
-- Catatan: Tabel dan kebijakan RLS sudah dibuat di dashboard Supabase pengguna.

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

create table if not exists public.user_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  billing_cycle_day int not null default 1 check (billing_cycle_day between 1 and 28),
  reminder_hour int not null default 19 check (reminder_hour between 0 and 23),
  updated_at timestamptz not null default now()
);

alter table public.transactions enable row level security;
alter table public.user_settings enable row level security;
