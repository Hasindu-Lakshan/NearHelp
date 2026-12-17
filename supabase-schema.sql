-- NearHelp database setup for Supabase (PostgreSQL)
-- Run this entire script in Supabase Dashboard > SQL Editor.
-- All client access is protected by Row Level Security.

create extension if not exists pgcrypto;

create table if not exists public.user_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('seeker','provider')) ,
  display_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.provider_profiles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  display_name text not null check (char_length(display_name) between 2 and 100),
  categories text[] not null check (cardinality(categories) > 0),
  phone_e164 text not null check (phone_e164 ~ '^\+[1-9][0-9]{7,14}$'),
  whatsapp_opt_in boolean not null default false,
  public_contact_consent boolean not null default false,
  country text not null,
  service_area text not null,
  address text,
  description text not null check (char_length(description) between 5 and 600),
  availability text not null default 'Available' check (availability in ('Available','By appointment','Unavailable')),
  price_text text,
  latitude double precision check (latitude is null or latitude between -90 and 90),
  longitude double precision check (longitude is null or longitude between -180 and 180),
  verification_status text not null default 'not_verified' check (verification_status in ('not_verified','pending','verified','rejected')) ,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((latitude is null) = (longitude is null)),
  check (whatsapp_opt_in = false or public_contact_consent = true)
);

create table if not exists public.service_requests (
  id uuid primary key default gen_random_uuid(),
  seeker_id uuid not null references auth.users(id) on delete cascade,
  provider_id uuid references public.provider_profiles(id) on delete set null,
  category text not null,
  description text not null check (char_length(description) between 5 and 1000),
  location_text text not null,
  urgency text not null check (urgency in ('Whenever convenient','Soon / today','Urgent','Emergency')),
  status text not null default 'New' check (status in ('New','Accepted','Declined','Completed','Cancelled')) ,
  created_at timestamptz not null default now()
);

create index if not exists provider_profiles_categories_idx on public.provider_profiles using gin(categories);
create index if not exists provider_profiles_area_idx on public.provider_profiles using gin(to_tsvector('simple', service_area));
create index if not exists service_requests_seeker_idx on public.service_requests(seeker_id, created_at desc);
create index if not exists service_requests_provider_idx on public.service_requests(provider_id, created_at desc);

alter table public.user_profiles enable row level security;
alter table public.provider_profiles enable row level security;
alter table public.service_requests enable row level security;

drop policy if exists "Users can read own profile" on public.user_profiles;
create policy "Users can read own profile" on public.user_profiles for select to authenticated using (auth.uid() = id);
drop policy if exists "Users can create own profile" on public.user_profiles;
create policy "Users can create own profile" on public.user_profiles for insert to authenticated with check (auth.uid() = id);
drop policy if exists "Users can update own profile" on public.user_profiles;
create policy "Users can update own profile" on public.user_profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

drop policy if exists "Public can view consented provider profiles" on public.provider_profiles;
create policy "Public can view consented provider profiles" on public.provider_profiles for select using (public_contact_consent = true);
drop policy if exists "Providers can create own profile" on public.provider_profiles;
create policy "Providers can create own profile" on public.provider_profiles for insert to authenticated with check (auth.uid() = user_id and public_contact_consent = true and exists (select 1 from public.user_profiles u where u.id = auth.uid() and u.role = 'provider'));
drop policy if exists "Providers can update own profile" on public.provider_profiles;
create policy "Providers can update own profile" on public.provider_profiles for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id and public_contact_consent = true);
drop policy if exists "Providers can delete own profile" on public.provider_profiles;
create policy "Providers can delete own profile" on public.provider_profiles for delete to authenticated using (auth.uid() = user_id);

drop policy if exists "Seekers can create own requests" on public.service_requests;
create policy "Seekers can create own requests" on public.service_requests for insert to authenticated with check (auth.uid() = seeker_id and exists (select 1 from public.user_profiles u where u.id = auth.uid() and u.role = 'seeker'));
drop policy if exists "Seekers and selected providers can view requests" on public.service_requests;
create policy "Seekers and selected providers can view requests" on public.service_requests for select to authenticated using (auth.uid() = seeker_id or exists (select 1 from public.provider_profiles p where p.id = provider_id and p.user_id = auth.uid()));
-- Request status changes are intentionally disabled until a server-side workflow is added.

-- Explicit least-privilege grants. RLS policies above remain mandatory.
grant select on public.user_profiles to authenticated;
grant insert (id, role, display_name) on public.user_profiles to authenticated;
grant update (display_name) on public.user_profiles to authenticated;

grant select on public.provider_profiles to anon, authenticated;
revoke insert on public.provider_profiles from authenticated;
grant insert (user_id, display_name, categories, phone_e164, whatsapp_opt_in, public_contact_consent, country, service_area, address, description, availability, price_text, latitude, longitude) on public.provider_profiles to authenticated;
revoke update on public.provider_profiles from authenticated;
grant update (display_name, categories, phone_e164, whatsapp_opt_in, public_contact_consent, country, service_area, address, description, availability, price_text, latitude, longitude) on public.provider_profiles to authenticated;
grant delete on public.provider_profiles to authenticated;

grant select on public.service_requests to authenticated;
grant insert (seeker_id, provider_id, category, description, location_text, urgency) on public.service_requests to authenticated;

-- Create a user_profiles row automatically for every new Auth user.
create or replace function public.handle_new_nearhelp_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.user_profiles (id, role, display_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'role','seeker'), nullif(new.raw_user_meta_data->>'display_name',''))
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created_nearhelp on auth.users;
create trigger on_auth_user_created_nearhelp after insert on auth.users for each row execute procedure public.handle_new_nearhelp_user();
