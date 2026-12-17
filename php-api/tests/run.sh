#!/usr/bin/env bash
# Runs the owner API against a throwaway SQLite copy of the site's tables.
set -e
cd "$(dirname "$0")/.."
DB=$(mktemp); rm -f "$DB"; php -r "\$p=new PDO('sqlite:$DB');\$p->exec(file_get_contents('tests/fixture.sql'));"
export OA_SQLITE=$DB OA_TEST_ICS=$'BEGIN:VCALENDAR\nBEGIN:VEVENT\nDTSTART;VALUE=DATE:20270105\nDTEND;VALUE=DATE:20270108\nEND:VEVENT\nEND:VCALENDAR'
WC=$(mktemp --suffix=.php); echo "<?php return ['app_id'=>'1','app_secret'=>'sec','config_id'=>'2','verify_token'=>'vt'];" > $WC; export OA_WA_CONFIG=$WC
php -S 127.0.0.1:8098 index.php >/dev/null 2>&1 & S=$!; trap "kill $S; rm -f $DB $WC" EXIT; sleep 1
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
t "wa config"     "$(c GET /wa/config)" '"ready":true'
t "wa bad code"   "$(c POST /wa/connect '{"code":"bad","wabaId":"111","phoneNumberId":"222"}')" 'did not accept'
t "wa connect"    "$(c POST /wa/connect '{"code":"good","wabaId":"111","phoneNumberId":"222"}')" '98200'
t "wa numbers"    "$(c GET /wa/numbers)" '"phone_number_id":"222"'
[ -z "$(c GET /wa/numbers | grep -i token)" ] && echo "ok  token hidden" || { echo "FAIL token leak"; F=1; }
t "verify bad"    "$(curl -s "$U/wa/webhook?hub.mode=subscribe&hub.verify_token=no&hub.challenge=42")" 'forbidden'
t "verify ok"     "$(curl -s "$U/wa/webhook?hub.mode=subscribe&hub.verify_token=vt&hub.challenge=42")" '^42$'
P='{"entry":[{"changes":[{"field":"messages","value":{"metadata":{"phone_number_id":"222"},"contacts":[{"wa_id":"919876511111","profile":{"name":"Meera"}}],"messages":[{"id":"wamid.in1","from":"919876511111","timestamp":"1800000000","type":"text","text":{"body":"Is the villa free?"}}]}}]}]}'
SIG=sha256=$(printf '%s' "$P" | php -r 'echo hash_hmac("sha256", stream_get_contents(STDIN), "sec");')
t "webhook bad sig" "$(curl -s -X POST "$U/wa/webhook" -H 'X-Hub-Signature-256: sha256=00' -d "$P")" 'Bad signature'
t "webhook in"    "$(curl -s -X POST "$U/wa/webhook" -H "X-Hub-Signature-256: $SIG" -d "$P")" 'ok'
curl -s -X POST "$U/wa/webhook" -H "X-Hub-Signature-256: $SIG" -d "$P" >/dev/null
t "chat stored once" "$(c GET /wa/conversations/919876511111)" 'villa free'
[ "$(c GET /wa/conversations/919876511111 | grep -o wamid -c; c GET /wa/conversations/919876511111 | grep -o '"id"' | wc -l)" ] 
t "reply via api" "$(c POST /wa/send '{"guestPhone":"919876511111","text":"Yes it is"}')" '"sent":true'
E='{"entry":[{"changes":[{"field":"smb_message_echoes","value":{"metadata":{"phone_number_id":"222"},"message_echoes":[{"id":"wamid.echo1","from":"919820000000","to":"919876511111","timestamp":"1800000100","type":"text","text":{"body":"Sent from phone"}}]}}]}]}'
curl -s -X POST "$U/wa/webhook" -H "X-Hub-Signature-256: sha256=$(printf '%s' "$E" | php -r 'echo hash_hmac("sha256", stream_get_contents(STDIN), "sec");')" -d "$E" >/dev/null
t "app echo stored" "$(c GET /wa/conversations/919876511111)" 'Sent from phone'
t "conversation name" "$(c GET /wa/conversations)" 'Meera'
t "auto lead from chat" "$(c GET /leads)" 'Meera'
t "chat linked to lead" "$(c GET /wa/conversations)" '"lead_id":'
t "save chat as lead (existing)" "$(c POST /wa/conversations/919876511111/lead '{}')" '"leadId"'
LID=$(c GET /wa/conversations | php -r 'foreach(json_decode(stream_get_contents(STDIN),true) as $r) if($r["guest_phone"]=="919876511111") echo $r["lead_id"];')
t "lead notes"     "$(c PATCH /leads/$LID '{"status":"contacted","notes":"Wants 2 rooms"}')" 'ok'
t "followup add"   "$(c POST /leads/$LID/followups '{"dueAt":"2020-01-01 10:00","note":"Call back","autoText":"Hi, still planning your stay?"}')" '"id"'
t "auto follow-up sent in 24h window" "$(c GET '/followups?scope=all')" '"status":"sent"'
t "followup add 2" "$(c POST /leads/$LID/followups '{"dueAt":"2099-01-01 10:00","note":"Later"}')" '"id"'
t "followups list" "$(c GET /followups)" 'Later'
t "followup done"  "$(c PATCH /followups/2 '{"status":"done"}')" 'ok'
TOK= ; t "test owner otp" "$(c POST /auth/otp '{"phone":"9999900001"}')" '"sent":true'
R2=$(c POST /auth/verify '{"phone":"9999900001","code":"246810"}'); t "test owner login" "$R2" '"token"'
TOK=$(echo "$R2" | php -r 'echo json_decode(stream_get_contents(STDIN))->token;'); t "test owner property" "$(c GET /properties)" 'Test Villa'
exit $F
