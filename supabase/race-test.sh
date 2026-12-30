#!/usr/bin/env bash
# 40 patients tap at the same moment, 25 times over. Exactly one must win each time.
# Usage: PGDATABASE=an_empty_test_db ./race-test.sh   (after loading schema.sql)
set -euo pipefail
bad=0
for round in $(seq 25); do
  psql -qAt -c "truncate clinics cascade;
    insert into clinics(name) values ('Test');
    insert into patients(clinic_id,first_name,phone,category,consent_at) select c.id,'P'||g, lpad(g::text,8,'0'),'x',now() from clinics c, generate_series(1,40) g;
    insert into offers(clinic_id,starts_at,category) select id, now()+interval '3 hours','x' from clinics;
    insert into offer_links(offer_id,patient_id) select o.id,p.id from offers o, patients p;"
  psql -qAt -c "select token from offer_links" > /tmp/tokens.$$
  psql -qAt -c "select now()+interval '1.2 seconds'" > /tmp/go.$$
  while read -r t; do
    psql -qAt -c "select from pg_sleep_until('$(cat /tmp/go.$$)')" -c "select claim_offer('$t')" &
  done < /tmp/tokens.$$ > /tmp/out.$$; wait
  won=$(grep -c '^yours$' /tmp/out.$$ || true); taken=$(grep -c '^taken$' /tmp/out.$$ || true)
  left=$(psql -qAt -c "select count(*) from patients")
  [ "$won $taken $left" = "1 39 39" ] || { bad=$((bad+1)); echo "round $round: won=$won taken=$taken left=$left"; }
done
rm -f /tmp/tokens.$$ /tmp/go.$$ /tmp/out.$$
echo "25 rounds, 40 taps each, rounds with a wrong result: $bad"; [ $bad = 0 ]
