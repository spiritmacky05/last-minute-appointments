// The booking rules, with no page code. The first valid tap wins; everyone else is told the slot is gone.
const Rules = (() => {
  const phone = s => { const d = String(s).replace(/\D/g, '').replace(/^(00)?45(?=\d{8}$)/, ''); return d.length === 8 ? d : null; };
  const token = () => { const a = new Uint8Array(12); crypto.getRandomValues(a); return [...a].map(b => 'abcdefghjkmnpqrstuvwxyzABCDEFGH23'[b & 31]).join(''); };
  const create = () => ({ patients: [], offers: [], links: {}, notices: [], next: 1 });

  function addPatient(s, { name, phone: p, category, consent }) {
    name = String(name || '').trim(); const n = phone(p || '');
    if (!name) return { error: 'name' };
    if (!n) return { error: 'phone' };
    if (consent !== true) return { error: 'consent' };           // no consent, nothing is stored
    if (s.patients.some(x => x.phone === n && x.category === category)) return { error: 'duplicate' };
    const patient = { id: s.next++, name, phone: n, category };
    s.patients.push(patient); return { patient };
  }
  // Removing a patient also kills any link already sent to them.
  function removePatient(s, id) {
    s.patients = s.patients.filter(p => p.id !== id);
    for (const t in s.links) if (s.links[t].patientId === id) delete s.links[t];
  }
  function sendOffer(s, { startsAt, category }, now = Date.now()) {
    if (!(startsAt > now)) return { error: 'past' };
    if (s.offers.some(o => o.startsAt === startsAt && (o.status === 'booked' || o.status === 'open'))) return { error: 'exists' };
    const to = s.patients.filter(p => p.category === category);
    if (!to.length) return { error: 'nobody' };
    const offer = { id: s.next++, startsAt, category, status: 'open', winner: null };
    s.offers.push(offer);
    const sms = to.map(p => { const t = token(); s.links[t] = { offerId: offer.id, patientId: p.id }; return { token: t, patient: { ...p } }; });
    return { offer, sms };
  }
  // Reading a link never books. Phones and spam filters open links by themselves.
  function look(s, t, now = Date.now()) {
    const l = s.links[t], o = l && s.offers.find(x => x.id === l.offerId);
    if (!o) return { state: 'invalid' };
    if (o.winner) return { state: o.winner.id === l.patientId ? 'yours' : 'taken', offer: o };
    if (o.startsAt <= now) return { state: 'expired', offer: o };
    return { state: 'open', offer: o };
  }
  function claim(s, t, now = Date.now()) {
    const r = look(s, t, now); if (r.state !== 'open') return r;
    const p = s.patients.find(x => x.id === s.links[t].patientId); if (!p) return { state: 'invalid' };
    r.offer.status = 'booked'; r.offer.winner = { ...p };
    s.patients = s.patients.filter(x => x.id !== p.id);          // the winner leaves the waitlist
    s.notices.unshift({ at: now, name: p.name, phone: p.phone, startsAt: r.offer.startsAt, category: r.offer.category });
    return { state: 'yours', offer: r.offer, justNow: true };
  }
  return { create, addPatient, removePatient, sendOffer, look, claim, phone };
})();
if (typeof module !== 'undefined') module.exports = Rules;
