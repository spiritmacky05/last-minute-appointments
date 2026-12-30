-- Two clinics must not see or change each other's data. Run after schema.sql; everything is rolled back.
begin;
insert into auth.users(id) values ('00000000-0000-0000-0000-00000000000a'),('00000000-0000-0000-0000-00000000000b');
insert into clinics values ('10000000-0000-0000-0000-000000000000','A'),('20000000-0000-0000-0000-000000000000','B');
insert into staff values ('00000000-0000-0000-0000-00000000000a','10000000-0000-0000-0000-000000000000'),('00000000-0000-0000-0000-00000000000b','20000000-0000-0000-0000-000000000000');
insert into patients(clinic_id,first_name,phone,category,consent_at) select id,'P'||name,'00000001','x',now() from clinics;
insert into offers(clinic_id,starts_at,category) select id,'2030-01-01 10:00+00','x' from clinics;  -- same time in both clinics
insert into offer_links(offer_id,patient_id) select o.id,p.id from offers o join patients p using (clinic_id);
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
do $$ begin
  assert (select count(*) from clinics)=1 and (select string_agg(first_name,',') from patients)='PA', 'A sees only A';
  assert (select count(*) from offers)=1, 'A sees one offer';
  assert (select count(*) from offer_links)=0, 'staff cannot read links';
  update patients set first_name='hacked' where clinic_id='20000000-0000-0000-0000-000000000000';
  assert not found, 'A cannot change B';
  begin
    insert into patients(clinic_id,first_name,phone,category,consent_at) values ('20000000-0000-0000-0000-000000000000','X','00000002','x',now());
    assert false, 'A added a patient to B';
  exception when insufficient_privilege then null; end;
end $$;
set local role anon;
do $$ begin assert (select count(*) from patients)=0, 'the public sees nothing'; end $$;
rollback;
\echo Clinics are separate: all checks passed
