-- Same rules for Supabase (PostgreSQL). The database, not the page, decides who was first.
create table patients (
  id uuid primary key default gen_random_uuid(),
  first_name text not null check (length(trim(first_name)) > 0),
  phone text not null check (phone ~ '^\d{8}$'),
  category text not null,
  consent_at timestamptz not null,               -- when the patient said yes
  unique (phone, category)
);
create table offers (
  id uuid primary key default gen_random_uuid(),
  starts_at timestamptz not null unique,         -- one offer per time
  category text not null,
  winner_name text, winner_phone text, booked_at timestamptz
);
create table offer_links (
  token text primary key default encode(sha256((gen_random_uuid()::text || gen_random_uuid()::text)::bytea), 'hex'),
  offer_id uuid not null references offers on delete cascade,
  patient_id uuid references patients on delete set null,
  won boolean not null default false
);
-- No public policies: patients can only reach the function below, never the tables.
alter table patients enable row level security;
alter table offers enable row level security;
alter table offer_links enable row level security;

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
  select * into p from patients where id = l.patient_id;
  if not found then return 'invalid'; end if;
  update offers set winner_name = p.first_name, winner_phone = p.phone, booked_at = now() where id = o.id;
  update offer_links set won = true where token = p_token;
  delete from patients where id = p.id;          -- the winner leaves the waitlist
  return 'yours';
end $$;
