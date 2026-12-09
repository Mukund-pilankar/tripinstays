# TripInStays backend (Phase 2)

Node 22 (no npm dependencies: `node:http`, `node:sqlite`, `node:crypto`, `node:test`). Implements `../docs/api-phase2.md`.

**Rule:** TripInStays never takes bookings, guest payments or commission. Bookings, payments, orders and refunds are records the owner keeps. Razorpay is used only for the owner's own add-on and credit purchases.

```
npm start      # API on :8080, scheduler every minute
npm test       # 13 tests
```

## What's here
- `src/routes/api.js`: owner/staff API under `/api/v1` with bearer tokens, role checks (owner, manager, staff, tripInStaysAgent) and per-property access. Add-on gates (Engage, Grow, Managed) and the free plan's 5 bookings a month.
- `src/whatsapp.js`: send queue with idempotency keys, retries (3), opt-in check, quiet hours (9 PM–9 AM owner time, marketing deferred), 24-hour window for free-form replies, credit deduction from `pricing_config`. Dry run when `WA_TOKEN` is unset.
- `src/jobs.js`: auto-reply, follow-ups (+2 h, +1 day, +3 days, stopped on reply, confirmed or lost), escalation every 30 min (staff → manager → owner), payment reminders 3 and 1 days before check-in, pre-arrival 2 days before and on the day, thank-you and review request, birthdays, anniversaries and stay anniversaries, and ID retention.
- `src/domain/`: GST (SAC 996311, CGST+SGST or IGST, bill of supply, credit note, per-property and per-financial-year numbering), Trusted Host score, response metrics, AES-256-GCM ID encryption, signed short-lived URLs, and a minimal PDF writer.
- `src/routes/public.js`: guest pages with no login and unguessable tokens. `/g/{token}` is the stay page (help button, guidebook, emergency info, add-on and food requests), `/g/{token}/form` is the guest form (ID, house rules, Form C), `/r/{token}` is the review page (every rating is kept, and 4–5 star reviewers also get a Google link), `/ref/{code}` is the referral page, and `/api/public/listings/{id}` serves the portal listing with badges, score, policies, price and reviews. None of these pages has a Book Now or pay button.
- `src/routes/hooks_admin.js`: WhatsApp webhook (inbound messages, STOP and status updates), Razorpay webhook (HMAC-verified), signed file access, and admin endpoints for the verification queue, pricing, festivals and agents.

## Environment
`PORT, DB_PATH, BASE_URL, JWT_SECRET, ID_ENCRYPTION_KEY (64 hex), URL_SIGNING_SECRET, ID_RETENTION_DAYS, WA_TOKEN, WA_VERIFY_TOKEN, WA_APP_SECRET, RAZORPAY_KEY_ID, RAZORPAY_KEY_SECRET, RAZORPAY_WEBHOOK_SECRET, ADMIN_TOKEN`

## Not done yet
- Meta template submission and status sync, Embedded Signup token exchange: need your Meta app credentials.
- Maps distance calculation for nearby places: needs a Maps API key.
- PDFs are plain text layouts; branded designs can come later.
- Merge this into the live tripinstays.com stack when we have access to that repo.
