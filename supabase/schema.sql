-- Same rules for Supabase (PostgreSQL). The database, not the page, decides who was first.
create table clinics (
  id uuid primary key default gen_random_uuid(),
  name text not null
);
create table staff (                             -- which clinic a signed-in user works for
  user_id uuid primary key references auth.users on delete cascade,
  clinic_id uuid not null references clinics on delete cascade
);
create table patients (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references clinics on delete cascade,
  first_name text not null check (length(trim(first_name)) > 0),
  phone text not null check (phone ~ '^\d{8}$'),
  category text not null,
  consent_at timestamptz not null,               -- when the patient said yes
  unique (clinic_id, phone, category)
);
create table offers (
  id uuid primary key default gen_random_uuid(),
  clinic_id uuid not null references clinics on delete cascade,
  starts_at timestamptz not null,
  category text not null,
  winner_name text, winner_phone text, booked_at timestamptz,
  unique (clinic_id, starts_at)                  -- one offer per time in each clinic
);
create table offer_links (
  token text primary key default encode(sha256((gen_random_uuid()::text || gen_random_uuid()::text)::bytea), 'hex'),
  offer_id uuid not null references offers on delete cascade,
  patient_id uuid references patients on delete set null,
  won boolean not null default false
);
-- Each clinic's staff see only their own clinic. Patients never reach the tables, only claim_offer.
-- offer_links has no policy on purpose: only the server that sends the texts can read the links.
alter table clinics enable row level security;
alter table staff enable row level security;
alter table patients enable row level security;
alter table offers enable row level security;
alter table offer_links enable row level security;

create function my_clinic() returns uuid
language sql stable security definer set search_path = public as
$$ select clinic_id from staff where user_id = auth.uid() $$;

create policy own_clinic on clinics for select to authenticated using (id = my_clinic());
create policy own_patients on patients for all to authenticated using (clinic_id = my_clinic()) with check (clinic_id = my_clinic());
create policy own_offers on offers for select to authenticated using (clinic_id = my_clinic());

create function claim_offer(p_token text) returns text
language plpgsql security definer set search_path = public as $$
declare l offer_links; p patients; o offers;
begin
  select * into l from offer_links where token = p_token;
  if not found then return 'invalid'; end if;
  -- The row lock: taps on the same time wait in line here.
  select * into o from offers where id = l.offer_id for update;
  if o.booked_at is not null then
    return case when (select won from offer_links where token = p_token) then 'yours' else 'taken' end;
  end if;
  if o.starts_at <= now() then return 'expired'; end if;
  select * into p from patients where id = l.patient_id and clinic_id = o.clinic_id;
  if not found then return 'invalid'; end if;
  update offers set winner_name = p.first_name, winner_phone = p.phone, booked_at = now() where id = o.id;
  update offer_links set won = true where token = p_token;
  delete from patients where id = p.id;          -- the winner leaves the waitlist
  return 'yours';
end $$;
