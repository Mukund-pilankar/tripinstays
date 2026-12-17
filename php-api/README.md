# Owner app API (PHP + MySQL)

Runs inside the live tripinstays.com site at `public/ownerapi/`, using the site's
`config/config.php` and `Database` class (database `tripinst_newdb`).

- Reads existing tables (`users`, `properties`, `enquiries`, `reviews`, `subscriptions`); writes only
  lead status/notes on the owner's own enquiries, `otp_logs` rows for app login, and `users.last_login_at`.
- Creates and uses new `oa_*` tables only (created automatically on first request).
- Records bookings and payments the owner collects directly. No bookings, payments or commission through the portal.
- Web owner pages: `/ownerapi/owner/`. API base for the app: `https://tripinstays.com/ownerapi/api/v1`.

Test: `php-api/tests/run.sh` (SQLite copy of the site tables, no live data).
