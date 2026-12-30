# Last-minute appointment filler

A demo for a dental clinic that fills a cancelled appointment by text message. Danish and English. All names and numbers are made up, and no real text messages are sent.

![The clinic desk beside four patient phones: one patient has the slot, another is told it is taken](screenshot.png)

## Try it

Open `index.html`. Send the free slot, open a link on one of the phones and tap yes. The first patient gets the slot and the rest are told it is taken.

## Rules it follows

- **First tap wins.** One winner per slot, even when two people tap at once.
- **Opening a link never books.** Phones and spam filters open links by themselves, so only the button counts.
- **No consent, nothing is stored.** Removing a patient also ends their links.
- **The winner leaves the waitlist,** and the clinic sees their name and number.

## Files

| File | What it does |
| --- | --- |
| `src/rules.js` | The booking rules, with 10 tests in `rules.test.js` |
| `src/page.html` | The page. `python3 build.py` makes `index.html` |
| `supabase/schema.sql` | The same rules as a database function for Supabase |
| `supabase/race-test.sh` | 40 taps at the same moment, 25 times over |
| `supabase/clinic-test.sql` | Checks that two clinics cannot see each other's data |

Run the tests: `node --test src/rules.test.js`

## Limits

The page is a sample that runs in one browser and forgets everything on reload. The page shows one clinic; the database file handles many, each with its own data. A real system adds sign-in for each clinic, the live database, and an SMS service such as GatewayAPI.

Designed by Joe Mc Lien Florin. Built with AI coding tools. Font: Schibsted Grotesk, SIL Open Font License.

MIT License. See `LICENSE`.
