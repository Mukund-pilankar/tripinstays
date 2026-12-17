#!/usr/bin/env bash
# Runs the owner API against a throwaway SQLite copy of the site's tables.
set -e
cd "$(dirname "$0")/.."
DB=$(mktemp); rm -f "$DB"; php -r "\$p=new PDO('sqlite:$DB');\$p->exec(file_get_contents('tests/fixture.sql'));"
export OA_SQLITE=$DB OA_TEST_ICS=$'BEGIN:VCALENDAR\nBEGIN:VEVENT\nDTSTART;VALUE=DATE:20270105\nDTEND;VALUE=DATE:20270108\nEND:VEVENT\nEND:VCALENDAR'
php -S 127.0.0.1:8098 index.php >/dev/null 2>&1 & S=$!; trap "kill $S; rm -f $DB" EXIT; sleep 1
U=http://127.0.0.1:8098/api/v1; F=0
c(){ curl -s -X "$1" "$U$2" -H 'Content-Type: application/json' ${TOK:+-H "Authorization: Bearer $TOK"} ${3:+-d "$3"}; }
t(){ if echo "$2" | grep -q -- "$3"; then echo "ok  $1"; else echo "FAIL $1: $2"; F=1; fi; }
t "otp unknown"   "$(c POST /auth/otp '{"phone":"9999999999"}')" 'No owner'
t "otp send"      "$(c POST /auth/otp '{"phone":"9820000000"}')" '"sent":true'
t "otp wrong"     "$(c POST /auth/verify '{"phone":"9820000000","code":"000000"}')" 'Wrong OTP'
R=$(c POST /auth/verify '{"phone":"9820000000","code":"123456"}'); t "otp ok" "$R" '"token"'
t "otp reused"    "$(c POST /auth/verify '{"phone":"9820000000","code":"123456"}')" 'expired'
t "no token"      "$(c GET /leads)" 'log in'
TOK=$(echo "$R" | php -r 'echo json_decode(stream_get_contents(STDIN))->token;')
t "properties own only" "$(c GET /properties)" 'Sea View'
t "leads own only" "$(c GET /leads)" 'Ravi'
[ -z "$(c GET /leads | grep Hidden)" ] && echo "ok  leads hide others" || { echo "FAIL leak"; F=1; }
t "lead status"   "$(c PATCH /leads/100 '{"status":"booked"}')" 'ok'
t "lead other owner" "$(c PATCH /leads/200 '{"status":"booked"}')" 'not found'
B=$(c POST /bookings '{"propertyId":10,"guestName":"Ravi","guestPhone":"9876500000","checkIn":"2027-01-01","checkOut":"2027-01-03","amount":10000}'); t "booking" "$B" '"id"'
t "booking clash" "$(c POST /bookings '{"propertyId":10,"guestName":"X","checkIn":"2027-01-02","checkOut":"2027-01-04"}')" '"overlapsBooking":1'
t "payment"       "$(c POST /bookings/1/payments '{"amount":4000,"date":"2027-01-01"}')" '"id"'
t "dues"          "$(c GET /dues)" '"due":6000'
t "expense"       "$(c POST /expenses '{"category":"Cleaning","amount":1500,"date":"2027-01-02"}')" '"id"'
t "pnl"           "$(c GET '/reports/pnl?month=2027-01')" '"profit":2500'
t "csv"           "$(c GET /reports/expenses.csv)" 'Cleaning'
t "task"          "$(c POST /tasks '{"title":"Deep clean","due":"2027-01-03"}')" '"id"'
t "inbox send"    "$(c POST /wa/send '{"guestPhone":"9876500000","text":"Hi"}')" 'wa.me'
t "conversations" "$(c GET /wa/conversations)" '9876500000'
t "reviews"       "$(c GET /reviews)" 'Lovely'
t "review reply"  "$(c POST /reviews/1/reply '{"reply":"Thanks"}')" 'ok'
t "ical add"      "$(c POST /ical-feeds '{"propertyId":10,"name":"Airbnb","url":"https://x/a.ics"}')" '"blocked":1'
t "ical other prop" "$(c POST /ical-feeds '{"propertyId":20,"url":"https://x/a.ics"}')" 'needed'
t "dashboard"     "$(c GET /dashboard)" '"leads30"'
t "password bad"  "$(c POST /auth/password '{"email":"asha@x.in","password":"no"}')" 'Invalid'
exit $F
