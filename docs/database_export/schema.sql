-- =============================================================================
-- RunTrack — šema za Beogradski maraton
-- Pokreni jednom u Supabase: Dashboard → SQL Editor → paste → Run.
-- Skripta je idempotentna (može i više puta).
-- =============================================================================

-- 1. PROFILI -----------------------------------------------------------------
-- Zrcalo auth.users + podaci iz aplikacije (ime, uloga, BIB, staza).
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'Trkač',
  role text not null default 'fan' check (role in ('runner', 'fan')),
  bib text unique,
  course text not null default 'half',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists profiles_bib_idx on public.profiles (bib);

-- Remove duplicate BIBs (keep the most recent profile per BIB)
do $$
begin
  delete from public.profiles p1
  using public.profiles p2
  where p1.bib = p2.bib
    and p1.bib is not null
    and p1.id < p2.id;
exception when others then
  -- Ignore if table doesn't exist yet or other constraint errors
  null;
end;
$$;

alter table public.profiles enable row level security;

drop policy if exists "profiles are public" on public.profiles;
create policy "profiles are public"
  on public.profiles for select using (true);

drop policy if exists "insert own profile" on public.profiles;
create policy "insert own profile"
  on public.profiles for insert with check (auth.uid() = id);

drop policy if exists "update own profile" on public.profiles;
create policy "update own profile"
  on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);

-- Profil se pravi automatski pri registraciji, iz user_metadata.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name, role, bib)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data ->> 'display_name', ''),
             split_part(coalesce(new.email, ''), '@', 1)),
    coalesce(nullif(new.raw_user_meta_data ->> 'role', ''), 'fan'),
    nullif(new.raw_user_meta_data ->> 'bib', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 2. POZICIJE ----------------------------------------------------------------
-- Jedan red po BIB-u; trkač ga stalno osvežava, navijači čitaju.
create table if not exists public.positions (
  bib text primary key,
  runner_id uuid references auth.users (id) on delete set null,
  course text not null default 'half',
  progress double precision not null default 0
    check (progress >= 0 and progress <= 1),
  distance_km numeric(5, 2) not null default 0,
  pace text,
  lat double precision,
  lng double precision,
  updated_at timestamptz not null default now()
);

create index if not exists positions_updated_idx on public.positions (updated_at desc);

alter table public.positions enable row level security;

drop policy if exists "positions are public" on public.positions;
create policy "positions are public"
  on public.positions for select using (true);

drop policy if exists "runner inserts own position" on public.positions;
create policy "runner inserts own position"
  on public.positions for insert with check (
    auth.uid() = runner_id and
    bib in (select bib from public.profiles where id = auth.uid())
  );

drop policy if exists "runner updates own position" on public.positions;
create policy "runner updates own position"
  on public.positions for update using (
    auth.uid() = runner_id and
    bib in (select bib from public.profiles where id = auth.uid())
  ) with check (
    auth.uid() = runner_id and
    bib in (select bib from public.profiles where id = auth.uid())
  );

-- 3. PRAĆENJA ----------------------------------------------------------------
create table if not exists public.follows (
  fan_id uuid not null references auth.users (id) on delete cascade,
  bib text not null,
  created_at timestamptz not null default now(),
  primary key (fan_id, bib)
);

alter table public.follows enable row level security;

drop policy if exists "fan reads own follows" on public.follows;
create policy "fan reads own follows"
  on public.follows for select using (auth.uid() = fan_id);

drop policy if exists "fan adds own follows" on public.follows;
create policy "fan adds own follows"
  on public.follows for insert with check (auth.uid() = fan_id);

drop policy if exists "fan removes own follows" on public.follows;
create policy "fan removes own follows"
  on public.follows for delete using (auth.uid() = fan_id);

-- 4. PROLAZNA VREMENA --------------------------------------------------------
create table if not exists public.splits (
  id bigint generated by default as identity primary key,
  bib text not null,
  runner_id uuid not null references auth.users (id) on delete cascade,
  distance_km numeric(5, 2) not null,
  elapsed_seconds integer not null,
  recorded_at timestamptz not null default now(),
  unique (bib, distance_km)
);

alter table public.splits enable row level security;

drop policy if exists "splits are public" on public.splits;
create policy "splits are public"
  on public.splits for select using (true);

drop policy if exists "runner inserts own splits" on public.splits;
create policy "runner inserts own splits"
  on public.splits for insert with check (auth.uid() = runner_id);

drop policy if exists "runner updates own splits" on public.splits;
create policy "runner updates own splits"
  on public.splits for update using (auth.uid() = runner_id) with check (auth.uid() = runner_id);

-- 5. POVRATNE INFORMACIJE ---------------------------------------------------
create table if not exists public.feedback (
  id bigint generated by default as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  category text not null,
  message text not null,
  created_at timestamptz not null default now()
);

alter table public.feedback enable row level security;

drop policy if exists "user submits own feedback" on public.feedback;
create policy "user submits own feedback"
  on public.feedback for insert with check (auth.uid() = user_id);

drop policy if exists "user reads own feedback" on public.feedback;
create policy "user reads own feedback"
  on public.feedback
  for select using (auth.uid() = user_id);

-- 5. REALTIME ----------------------------------------------------------------
-- Bez ovoga navijač ne dobija nove pozicije bez osvežavanja.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'positions'
  ) then
    execute 'alter publication supabase_realtime add table public.positions';
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'splits'
  ) then
    execute 'alter publication supabase_realtime add table public.splits';
  end if;
end;
$$;

-- 6. PROVERA -----------------------------------------------------------------
-- Očekivano: 4 reda (follows, positions, profiles, splits).
select table_name
from information_schema.tables
where table_schema = 'public'
  and table_name in ('profiles', 'positions', 'follows', 'splits')
order by table_name;
