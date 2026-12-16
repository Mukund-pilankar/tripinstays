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

## Guest experience (2.3)
Add-ons, food, in-stay orders and deposit refunds are requests and records. The guest pays the owner directly.
- `GET/PUT /properties/{id}/price-breakdown` `{baseRate, taxesPercent, securityDeposit, included: [name], extras: [{name, priceInr}]}`
- `GET/PUT /properties/{id}/policies` `[{key: pets|unmarried_couples|groups|alcohol|loud_music|outside_food|smoking|early_late_checkin|cancellation|id_required, allowed, note}]` plus `checkInTime, checkOutTime`
- `GET/PUT /properties/{id}/location` `{lat, lng, landmarks, parkingType, parkingCars, nearby: [{category, name, km}]}`; `POST /properties/{id}/location/nearby/recalculate` (server uses a maps API)
- `GET/POST /properties/{id}/videos` `{title, url | upload (multipart, compressed), coverUrl, roomName?}`
- Verification: `GET /verification` → `{property, owner: notStarted|submitted|verified|rejected, missing}`; `POST /verification/documents`, `POST /verification/video-call`
- Trusted Host: `GET /trust` → `{score, breakdown, tips, responseBadge}`. Formula (0–100): reply rate × 25 + response time × 20 (15 min or less = full, 240 min or more = 0, linear between) + rating/5 × 25 + min(reviews, 50)/50 × 10 + 5 per verification (property, owner) + 10 × (1 − min(owner cancellation rate × 5, 1)). Recomputed nightly and on events. Used in portal ranking.
- Catalog: `GET/POST/PATCH /properties/{id}/catalog` `{name, category, priceInr, photo, leadTimeHours, mealType?: veg|nonVeg|jain, available}`
- Orders: `GET /orders?bookingId=`, `PATCH /orders/{id}` `{status: accepted|declined|modified, qty?, orderStatus?: newOrder|preparing|served}`. Accepted items are added to the booking's extra charges; kitchen/caretaker staff get a push notification.
- Guidebook: `GET/PUT /properties/{id}/guidebook` `{wifiName, wifiPassword, houseRules, checkoutSteps, howTos, eatVisit, emergency}`; public link `/g/guide/{propertyToken}`, poster `…/poster.pdf` (QR).
- In-stay help: inbound WhatsApp messages containing a booking reference from the guest page are tagged `in_stay` with top priority.
- Deposit: `GET/PUT /bookings/{id}/deposit` `{deposit, deductions: [{reason, amount, photos}], checkInPhotos, checkOutPhotos, mode, refundedAt}`; saving with `refundedAt` sends the summary with photos on WhatsApp.
- Reviews: `GET /reviews`, `POST /reviews/{id}/reply`. Never filtered or hidden. 4–5 star reviewers also see the property's Google review link.
- Repeat offer: `GET/PUT /repeat-offer` `{text, validUntil, enabled}`; returning guests (same phone) get the flag on leads and the offer in the auto-reply.

### Public guest-page data (served by the backend, no login, unguessable token)
- `GET /public/stay/{token}` → booking summary, price breakdown, policies, location, guidebook, emergency info, help link, catalog, orders
- `POST /public/stay/{token}/orders` `{itemId, qty, note}` (request; "Pay at property")
- `GET /public/form/{token}`, `POST /public/form/{token}` guest details, ID uploads, house-rules signature, Form C fields
- `GET /public/review/{token}`, `POST /public/review/{token}` `{stars, text, photos}`
- `GET /ref/{code}` → referral landing, creates a tagged lead

## Money and expenses (records only, Pro+, owner/manager)
- `POST /expenses` `{propertyId, category: groceries|utilities|maintenance|cleaning|laundry|salaries|commissionsToAgents|marketing|taxes|rent|other, amount, date, mode, note, receiptBase64?}` (receipt stored encrypted); `GET /expenses`
- `POST /payouts` `{propertyId, payee, role: caretaker|cook|cleaner|manager|other, amount, date, paid?, note}`; `POST /payouts/{id}/paid`
- `GET /reports/pnl?month=YYYY-MM&propertyId=` → `{revenue, expenses, payouts, profit, byCategory}` (revenue = recorded booking totals; payouts count when marked paid)
- `GET /reports/expenses.csv`

## Operations
- `GET /tasks` (staff see only tasks for their properties assigned to them or unassigned), `POST /tasks` `{propertyId, kind: housekeeping|maintenance|staff, title, priority, assignee, due, checklist: [label], cost?}`, `PATCH /tasks/{id}` `{toggle: index | status}`
- Check-out automatically creates one turnover housekeeping task (8-item checklist) due before the next check-in, or 4 hours later.
- A finished maintenance task with a cost is recorded once as a maintenance expense.

## Food and extras
- Catalog items may carry `stockId` and `available`. Unavailable items are hidden on the guest page and refused (`409`).
- `GET /stock`, `PUT /stock/{id}` `{propertyId, name, qty, lowAt}`. Accepting an order reserves stock (`409 out_of_stock`), declining after acceptance releases it, and acceptance adds the item to the booking's extra charges.
- `GET /kitchen/prep` returns accepted quantities per item.

## Trust and growth
- `GET /growth/sources` returns leads, confirmed bookings and conversion per source, best first.
- `GET /growth/listing/{propertyId}` returns `{score, missing}`. Weights: 15+ photos 20, video 15, price breakdown 15, policies 10, location 10, guidebook 10, both verifications 10, 5+ reviews 10.

## Calendar sync (iCal)
- `GET /ical/{propertyPublicToken}.ics` (public) lists blocking bookings with dates only and no guest details. Paste it into the OTA extranet.
- `GET/POST /ical-feeds` `{propertyId, name, url (https)}`, `DELETE /ical-feeds/{id}`. A job runs every 15 minutes and replaces each feed's blocked ranges, recording the error on failure (for example "Link returned 404").
- Direct bookings that overlap an OTA-blocked range get `409 overlap`.
