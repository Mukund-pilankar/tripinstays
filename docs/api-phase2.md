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

## Guest Engagement (2.1)
- `GET/PUT /engagement/auto-replies/{propertyId}` `{templateName, afterHoursTemplateName, mediaIds, workStartHour, workEndHour, enabled}` (Engage+)
- `GET/PUT /engagement/follow-up-sequence` `{stepsMinutes: [120, 1440, 4320]}` (max 5). `GET /leads/{id}/follow-up` → `{sent, total, stoppedBy?: guestReplied|ownerReplied|confirmed|lost}`
- `GET/PUT /engagement/escalation` `{afterMinutes: 30, callAlert: false}`; ladder staff → manager → owner via push.
- `GET /engagement/score?days=30|90` → `{score, pctReplied, medianFirstResponseSec, pctFollowedUp, conversion, missedLeads, avgBookingValueInr, estimatedLossInr, trend: [number]}`. Free plans get `score` and `estimatedLossInr` only. Weekly push every Monday 9 AM.
- `GET/POST /segments` `{name, propertyId?, city?, tag?, optIn?, birthdayThisMonth?, lastStayWithinDays?}`; `POST /guests/import` (CSV or contacts; imported guests are not opted in)
- `GET /festivals?year=` → `[{name, date, suggestedSendDate}]`
- `GET/POST /campaigns` `{name, segmentId, templateName, creative?, scheduledAt}`; `POST /campaigns/{id}/approve`; report fields `sent, delivered, read, replied, leads, bookingsRecorded`. Marketing goes only to opted-in guests.
- `GET /referrals`; `POST /referrals/{code}/reward-given`. `/ref/{code}` creates a lead tagged with the referrer. No money moves.
- Managed: `GET /managed/calls` → `[{leadName, outcome: interested|notReachable|booked|notInterested, notes, at}]`, `POST /managed/instructions {text}`, `GET /managed/report?month=` → PDF.
- Role `tripInStaysAgent`: access only to properties with an active Managed add-on.

## Stays and guests (2.2)
All amounts are records: "Recorded by you, collected directly". No gateway for guest money.
- `GET/POST /bookings`, `GET/PATCH /bookings/{id}`. Booking: `{id, propertyId, unit?, guestId, leadId?, checkIn, checkOut, actualCheckIn?, actualCheckOut?, adults, children, pets, mealPlan, rate: {roomRent, extraPerson, food, addOns, discount, taxes}, securityDeposit, source: portalLead|whatsapp|walkIn|repeat|referral|otaOther, status: tentative|confirmed|checkedIn|checkedOut|cancelled|noShow, notes, assignedStaff, timeline}`. `409 overlap` on clashes with bookings or blocked dates. Confirming a booking blocks the dates in the Phase 1 availability calendar (portal shows them unavailable), marks the lead Confirmed and updates the guest.
- Free plan: 5 bookings per month (`402 plan_limit`).
- `POST /bookings/{id}/payments` `{amount, at, mode: cash|upi|bankTransfer|cardAtProperty|other, reference, receiptPhoto (multipart), receivedBy, isRefund}`; `GET /dues`.
- Payment reminder cron: 3 and 1 days before check-in while balance > 0, utility template with the owner's UPI ID/QR.
- `GET /occupancy?month=&propertyId=` → `{occupancyPct, recordedRevenue, cells}`.
- PDFs (server side): `POST /bookings/{id}/confirmation` → `{pdfUrl}`; `POST /bookings/{id}/invoices` `{creditNote?}` → Invoice `{number, kind: taxInvoice|billOfSupply|creditNote, date, sac: 996311, taxable, cgst, sgst, igst, total, pdfUrl}`. Numbering `INV|BOS|CN/{propertyCode}/{FY e.g. 2026-27}/{seq 4 digits}`, per property and financial year. CGST+SGST when place of supply = owner state, else IGST. Rate from `GET/PUT /settings/gst {legalName, gstin?, address, stateCode, ratePercent}`. `GET /invoices/export.csv|xlsx`.
- Send with one tap: `POST /bookings/{id}/send` `{doc: confirmation|invoice}` via document-header template.
- Guest form: `GET /bookings/{id}/guest-form` → `{link: /g/{token}/form, submitted, rulesSigned, guests: [{name, address, nationality, purpose, vehicleNo, id: {type, maskedNumber, signedUrl}, formC?}]}`. `POST /bookings/{id}/ids` (desk scan, compressed).
- ID storage: encrypted at rest, signed URLs valid 5 minutes, only owner/manager roles, every view logged (`GET /audit/id-views`), auto-delete after `settings.idRetentionDays` (default 90). Aadhaar always masked to last 4.
- Form C: fields passportNo, visaNo, visaType, issueDate, issuePlace, arrivalInIndia, nextDestination; `GET /bookings/{id}/form-c.pdf`; `POST /bookings/{id}/form-c` `{guestName, submissionNo}`. Reminder push if not recorded 18 h after arrival. Government portal is never automated.
- Check-out: `POST /bookings/{id}/checkout` `{at, extraCharges, settlement}` triggers thank-you + review automation.
- Pre-arrival: `GET/PUT /properties/{id}/pre-arrival` `{mapsPin, landmarks, checkInTime, houseRules, caretakerName, caretakerPhone, parking, upiId, daysBefore: [2, 0]}`; cron sends at 10 AM owner time.
- Dashboard: `GET /dashboard/today` → `{arrivals, departures, inHouse, guestFormsPending, formCPending, duesThisWeek, occupancyPct}`.
