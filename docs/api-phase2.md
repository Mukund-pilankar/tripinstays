# TripInStays Owner API: Phase 2 contract

Base: `/api/v1`, JSON, owner/staff bearer token. All times ISO 8601, owner time zone default `Asia/Kolkata`.
**Rule:** TripInStays never takes bookings, guest payments or commission. Amounts below are records of money the owner collects directly. The only payments are the owner's own subscription, add-on and credit purchases (Razorpay payment links).

## Plans and add-ons
- `GET /addons` → `[{id: "engage"|"grow"|"managed", name, monthlyPriceInr, monthlyCredits, features: [string]}]`
- `GET /subscription` → `{plan: "free"|"pro"|"business", addOns: [id], renewsAt}`
- `POST /purchases` `{addOnId?|creditPackId?}` → `{paymentLink}` (Razorpay). Webhook `razorpay.payment_link.paid` activates it.

## Guests
- `GET /guests?q=&tag=&optIn=` → `[Guest]`
- Guest: `{id, name, phone (E.164, unique per owner), email, city, birthday, anniversary, familySize, tags, preferredPropertyId, language, marketingOptIn, optInAt, optInSource, notes, lifetimeStays, lifetimeValueInr, lastStay, source: portal|whatsapp|walkIn|referral|other}`
- `POST /guests/from-lead/{leadId}` → Guest (matches by phone; called when a lead becomes confirmed)
- `PATCH /guests/{id}`; `POST /guests/{id}/opt-in` `{optIn, source}`
- `GET /guests/duplicates` → `[[Guest]]`; `POST /guests/merge` `{keepId, duplicateId}` → Guest (opt-in kept only if both consented)

## WhatsApp templates
- `GET /wa/numbers/{numberId}/templates` → `[{id, name, language, category: marketing|utility|authentication, status: approved|pending|rejected, body, rejectedReason?}]`
- `POST /wa/numbers/{numberId}/templates` `{name, language, category, body, examples}` → submits to Meta
- `POST /wa/numbers/{numberId}/templates/starter` → pre-submits the starter library (EN + HI)
- `GET /wa/conversations/{id}/window` → `{open, closesAt}` (24-hour customer service window)
- Server rejects free-form sends outside the window (`409 window_closed`) and marketing to non-opted-in guests (`403 no_opt_in`).

## Message credits
- `GET /credits/wallet` → `{balance, history: [{at, delta, note}]}`
- `GET /credits/packs` → `[{id, credits, priceInr}]`; `GET /credits/pricing` → `{marketing, utility}` credits per message
- `POST /campaigns/estimate` `{templateId, audience}` → `{recipients, credits, balance, affordable}`; send is refused when not affordable (`402 low_balance`).

## Automations
- `GET/POST /automations`, `PATCH/DELETE /automations/{id}`
- Rule: `{id, name, trigger, delayMinutes, conditions: {propertyId?, source?, status?, tag?}, action: sendTemplate|notifyStaff|assign|createTask|escalate, templateName?, quietStartHour: 21, quietEndHour: 9, enabled}`
- Triggers: `lead_created, lead_no_reply, booking_created, checkin_day_minus_N, checkout, birthday, anniversary, stay_anniversary, festival_date, balance_due`
- `GET /automations/runs?ruleId=` → `[{ruleId, guestName, at, status: sent|delivered|read|replied|failed, failReason?}]`

## Webhooks (server receives)
- Meta WhatsApp: messages (inbound, opens window; `STOP`/`UNSUBSCRIBE` → opt-out), statuses (sent/delivered/read/failed → run log), template status updates.
- Razorpay: payment link paid (owner purchases only).

## Cron jobs (server)
- Every minute: due automation steps (respect quiet hours; marketing never at night), follow-up cancellation on reply/status change.
- Every 15 min: lead no-reply escalation timers.
- Daily 08:00: birthdays, anniversaries, stay anniversaries, festival campaigns, check-in minus N, balance due.
- Nightly: response score and Trusted Host score recompute; template status sync.

Steps 2.1–2.3 extend this file with their endpoints.
