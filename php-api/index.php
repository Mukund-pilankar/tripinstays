<?php
declare(strict_types=1);

require __DIR__ . '/lib.php';
require __DIR__ . '/wa.php';
require __DIR__ . '/more.php';
require __DIR__ . '/properties.php';
/** Demo login for the TripInStays team: fixed OTP for this one number only. Its listing stays inactive (never public). */
const OA_TEST_MOBILE = '9999900001';
const OA_TEST_OTP = '246810';
const OA_BOOKING_STATUSES = ['tentative', 'confirmed', 'checkedIn', 'checkedOut', 'cancelled', 'noShow'];

header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Headers: Authorization, Content-Type');
header('Access-Control-Allow-Methods: GET, POST, PATCH, DELETE, OPTIONS');
$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
if ($method === 'OPTIONS') { http_response_code(204); return; }

$path = '/' . trim((string) ($_GET['r'] ?? parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH)), '/');
$path = preg_replace('#^.*?/api/v1#', '', $path);
$GLOBALS['oa_raw_body'] = (string) file_get_contents('php://input');
$body = json_decode($GLOBALS['oa_raw_body'], true) ?: $_POST;

try {
    oa_migrate();
    oa_wa_migrate();
    oa_fu_migrate();
    oa_more_migrate();
    oa_route($method, $path, $body, $_GET);
} catch (Throwable $e) {
    error_log('ownerapi: ' . $e->getMessage());
    oa_fail('Server error', 500);
}

function oa_route(string $m, string $p, array $b, array $q): void
{
    // ---- auth (no token) ----
    if ($m === 'POST' && $p === '/auth/otp') {
        $phone = oa_phone((string) ($b['phone'] ?? ''));
        if ($phone === OA_TEST_MOBILE) oa_test_owner();
        $u = $phone ? oa_one("SELECT id FROM users WHERE mobile LIKE ? AND role IN ('owner','admin','super_admin') AND is_active = 1", ['%' . $phone]) : null;
        if (!$u) { oa_fail('No owner account with this mobile. Register on tripinstays.com first.', 404); return; }
        $recent = oa_one("SELECT COUNT(*) c FROM otp_logs WHERE mobile = ? AND purpose = 'app_login' AND created_at > ?", [$phone, date('Y-m-d H:i:s', time() - 900)]);
        if ((int) $recent['c'] >= 5) { oa_fail('Too many OTP requests. Try again in 15 minutes.', 429); return; }
        $code = $phone === OA_TEST_MOBILE ? OA_TEST_OTP : (getenv('OA_SQLITE') ? '123456' : (string) random_int(100000, 999999));
        oa_insert('otp_logs', ['mobile' => $phone, 'otp_code' => oa_otp_hash($phone, $code), 'purpose' => 'app_login', 'reference_id' => $u['id'], 'expires_at' => date('Y-m-d H:i:s', time() + 300), 'ip_address' => $_SERVER['REMOTE_ADDR'] ?? null, 'created_at' => oa_now()]);
        if ($phone !== OA_TEST_MOBILE) oa_send_sms($phone, "$code is your TripInStays owner app login OTP. Valid 5 minutes.");
        oa_json(['sent' => true]);
        return;
    }
    if ($m === 'POST' && $p === '/auth/verify') {
        $phone = oa_phone((string) ($b['phone'] ?? ''));
        $row = oa_one("SELECT * FROM otp_logs WHERE mobile = ? AND purpose = 'app_login' AND is_verified = 0 ORDER BY id DESC LIMIT 1", [$phone]);
        if (!$row || strtotime($row['expires_at']) < time() || (int) $row['attempts'] >= 5) { oa_fail('OTP expired. Request a new one.', 401); return; }
        if (!hash_equals($row['otp_code'], oa_otp_hash($phone, (string) ($b['code'] ?? '')))) {
            oa_q('UPDATE otp_logs SET attempts = attempts + 1 WHERE id = ?', [$row['id']]);
            oa_fail('Wrong OTP', 401); return;
        }
        oa_q('UPDATE otp_logs SET is_verified = 1 WHERE id = ?', [$row['id']]);
        oa_json(oa_session((int) $row['reference_id']));
        return;
    }
    if ($m === 'POST' && $p === '/auth/password') {
        $u = oa_one("SELECT * FROM users WHERE email = ? AND role IN ('owner','admin','super_admin') AND is_active = 1", [trim((string) ($b['email'] ?? ''))]);
        if (!$u || !$u['password'] || !password_verify((string) ($b['password'] ?? ''), $u['password'])) { oa_fail('Invalid email or password.', 401); return; }
        oa_json(oa_session((int) $u['id']));
        return;
    }
    if ($m === 'GET' && $p === '/health') { oa_json(['ok' => true]); return; }
    if (oa_wa_public($m, $p, $q)) return;
    if (oa_pay_public($m, $p, $b, $q)) return;

    $me = oa_auth($_SERVER['HTTP_AUTHORIZATION'] ?? ($_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? null));
    if (!$me) { oa_fail('Please log in again.', 401); return; }
    $o = (int) $me['id'];

    // ---- profile & properties ----
    if ($m === 'GET' && $p === '/me') { oa_json(oa_session($o, false)); return; }
    if ($m === 'GET' && $p === '/properties') {
        $rows = oa_all('SELECT id, title AS name, slug, status, price_per_night, bedrooms, max_guests, is_premium, view_count, contact_unlock_count, whatsapp_click_count, call_click_count FROM properties WHERE owner_id = ? ORDER BY id DESC', [$o]);
        foreach ($rows as &$r) { $im = oa_one('SELECT thumbnail_path, path FROM property_images WHERE property_id = ? ORDER BY is_primary DESC, sort_order LIMIT 1', [$r['id']]); $r['thumb'] = $im ? oa_img_url($im['thumbnail_path'] ?: $im['path']) : null; }
        oa_json($rows);
        return;
    }
    if ($m === 'GET' && $p === '/dashboard') {
        $since = date('Y-m-d', strtotime('-30 days'));
        oa_json([
            'leads30' => (int) oa_one('SELECT COUNT(*) c FROM enquiries WHERE owner_id = ? AND created_at >= ?', [$o, $since])['c'],
            'newLeads' => (int) oa_one("SELECT COUNT(*) c FROM enquiries WHERE owner_id = ? AND status = 'new' AND owner_archived = 0", [$o])['c'],
            'views' => (int) (oa_one('SELECT SUM(view_count) c FROM properties WHERE owner_id = ?', [$o])['c'] ?? 0),
            'upcoming' => oa_all('SELECT id, guest_name, check_in, check_out FROM oa_bookings WHERE owner_id = ? AND check_out >= ? AND status <> ? ORDER BY check_in LIMIT 5', [$o, date('Y-m-d'), 'cancelled']),
            'dues' => oa_dues($o),
        ]);
        return;
    }

    // ---- leads (existing enquiries table, owner's rows only) ----
    if ($m === 'GET' && $p === '/leads') {
        oa_json(oa_all("SELECT e.id, e.property_id, p.title AS property, e.guest_name AS name, e.guest_mobile AS phone, e.guest_email AS email, e.check_in_date AS check_in, e.check_out_date AS check_out, e.guest_count AS guests, e.message, e.source, e.status, e.owner_notes AS notes, e.created_at FROM enquiries e LEFT JOIN properties p ON p.id = e.property_id WHERE e.owner_id = ? AND e.owner_archived = 0 ORDER BY e.id DESC LIMIT 500", [$o]));
        return;
    }
    if ($m === 'PATCH' && preg_match('#^/leads/(\d+)$#', $p, $x)) {
        $map = ['new' => 'new', 'contacted' => 'contacted', 'follow_up' => 'contacted', 'quoted' => 'contacted', 'booked' => 'closed', 'lost' => 'closed', 'closed' => 'closed'];
        $sets = []; $vals = [];
        if (isset($b['status'])) { if (!isset($map[$b['status']])) { oa_fail('Unknown status'); return; } $sets[] = 'status = ?'; $vals[] = $map[$b['status']]; }
        if (isset($b['notes'])) { $sets[] = 'owner_notes = ?'; $vals[] = (string) $b['notes']; }
        if (!$sets) { oa_fail('Nothing to update'); return; }
        $vals[] = (int) $x[1]; $vals[] = $o;
        $n = oa_q('UPDATE enquiries SET ' . implode(', ', $sets) . ' WHERE id = ? AND owner_id = ?', $vals)->rowCount();
        $n ? oa_json(['ok' => true]) : oa_fail('Lead not found', 404);
        return;
    }

    if (oa_wa_owner($m, $p, $b, $o)) return;
    if (oa_fu_routes($m, $p, $b, $q, $o)) return;
    if (oa_more_routes($m, $p, $b, $q, $o)) return;
    if (oa_prop_routes($m, $p, $b, $o)) return;

    // ---- inbox: WhatsApp Business chats (webhook) plus messages the owner logs ----
    if ($m === 'GET' && $p === '/wa/conversations') {
        $rows = oa_all('SELECT guest_phone, MAX(guest_name) AS guest_name, MAX(number_id) AS number_id, SUM(CASE WHEN outgoing = 0 THEN 1 ELSE 0 END) AS received, MAX(created_at) AS last_at, COUNT(*) AS count FROM oa_messages WHERE owner_id = ? GROUP BY guest_phone ORDER BY last_at DESC', [$o]);
        foreach ($rows as &$r) $r['lead_id'] = oa_lead_for($o, (string) $r['guest_phone']);
        oa_json($rows);
        return;
    }
    if ($m === 'GET' && preg_match('#^/wa/conversations/(\d+)$#', $p, $x)) {
        oa_json(oa_all('SELECT id, text, outgoing, status, created_at FROM oa_messages WHERE owner_id = ? AND guest_phone = ? ORDER BY created_at, id', [$o, $x[1]]));
        return;
    }
    if ($m === 'POST' && $p === '/wa/send') {
        $phone = preg_replace('/\D/', '', (string) ($b['guestPhone'] ?? ''));
        $text = trim((string) ($b['text'] ?? ''));
        if (strlen($phone) < 10 || $text === '') { oa_fail('Guest mobile and message are needed'); return; }
        [$waId, $err, $numId] = oa_wa_send($o, $phone, $text, isset($b['numberId']) ? (int) $b['numberId'] : null);
        if ($err) { oa_fail($err, 422); return; }
        $id = oa_insert('oa_messages', ['owner_id' => $o, 'number_id' => $numId, 'guest_phone' => $phone, 'guest_name' => $b['guestName'] ?? null, 'text' => $text, 'outgoing' => 1,
            'status' => $waId ? 'sent' : 'logged', 'wa_id' => $waId, 'created_at' => oa_now()]);
        oa_json(['id' => $id, 'sent' => (bool) $waId, 'whatsappLink' => $waId ? null : 'https://wa.me/' . (strlen($phone) === 10 ? '91' : '') . $phone . '?text=' . rawurlencode($text)]);
        return;
    }

    // ---- bookings & payments (records only; owner collects money directly) ----
    if ($m === 'GET' && $p === '/bookings') {
        $rows = oa_all('SELECT b.*, p.title AS property FROM oa_bookings b LEFT JOIN properties p ON p.id = b.property_id WHERE b.owner_id = ? ORDER BY b.check_in DESC', [$o]);
        foreach ($rows as &$r) {
            $r['payments'] = oa_all('SELECT id, amount, method, paid_on, note FROM oa_payments WHERE booking_id = ? AND owner_id = ? ORDER BY paid_on', [$r['id'], $o]);
            $r['paid'] = array_sum(array_column($r['payments'], 'amount'));
        }
        oa_json($rows);
        return;
    }
    if ($m === 'POST' && $p === '/bookings') {
        $ci = (string) ($b['checkIn'] ?? ''); $co = (string) ($b['checkOut'] ?? '');
        if (!trim((string) ($b['guestName'] ?? '')) || !strtotime($ci) || !strtotime($co) || $co <= $ci) { oa_fail('Guest name and valid dates are needed'); return; }
        $pid = isset($b['propertyId']) ? (int) $b['propertyId'] : null;
        if ($pid && !oa_one('SELECT id FROM properties WHERE id = ? AND owner_id = ?', [$pid, $o])) { oa_fail('Property not found', 404); return; }
        $clash = $pid ? oa_one("SELECT id FROM oa_bookings WHERE owner_id = ? AND property_id = ? AND status <> 'cancelled' AND check_in < ? AND check_out > ?", [$o, $pid, $co, $ci]) : null;
        $id = oa_insert('oa_bookings', ['owner_id' => $o, 'property_id' => $pid, 'enquiry_id' => $b['leadId'] ?? null, 'guest_name' => trim((string) $b['guestName']), 'guest_phone' => oa_phone((string) ($b['guestPhone'] ?? '')) ?: null, 'check_in' => $ci, 'check_out' => $co, 'guests' => (int) ($b['guests'] ?? 1), 'amount' => (float) ($b['amount'] ?? 0), 'status' => in_array($b['status'] ?? '', OA_BOOKING_STATUSES, true) ? $b['status'] : 'confirmed', 'notes' => $b['notes'] ?? null, 'created_at' => oa_now()]);
        oa_json(['id' => $id, 'overlapsBooking' => $clash ? (int) $clash['id'] : null], 201);
        return;
    }
    if ($m === 'PATCH' && preg_match('#^/bookings/(\d+)$#', $p, $x)) {
        if (!in_array($b['status'] ?? '', OA_BOOKING_STATUSES, true)) { oa_fail('Unknown status'); return; }
        $n = oa_q('UPDATE oa_bookings SET status = ? WHERE id = ? AND owner_id = ?', [$b['status'], (int) $x[1], $o])->rowCount();
        $n ? oa_json(['ok' => true]) : oa_fail('Booking not found', 404);
        return;
    }
    if ($m === 'POST' && preg_match('#^/bookings/(\d+)/payments$#', $p, $x)) {
        if (!oa_one('SELECT id FROM oa_bookings WHERE id = ? AND owner_id = ?', [(int) $x[1], $o])) { oa_fail('Booking not found', 404); return; }
        $amt = (float) ($b['amount'] ?? 0);
        if ($amt == 0.0) { oa_fail('Amount is needed'); return; }
        $id = oa_insert('oa_payments', ['owner_id' => $o, 'booking_id' => (int) $x[1], 'amount' => $amt, 'method' => (string) ($b['method'] ?? 'cash'), 'paid_on' => (string) ($b['date'] ?? date('Y-m-d')), 'note' => $b['note'] ?? null]);
        oa_json(['id' => $id], 201);
        return;
    }
    if ($m === 'GET' && $p === '/dues') { oa_json(oa_dues($o)); return; }

    // ---- money ----
    if ($m === 'GET' && $p === '/expenses') {
        oa_json(oa_all('SELECT * FROM oa_expenses WHERE owner_id = ? ORDER BY date DESC, id DESC LIMIT 1000', [$o]));
        return;
    }
    if ($m === 'POST' && $p === '/expenses') {
        $amt = (float) ($b['amount'] ?? 0);
        if ($amt <= 0 || !trim((string) ($b['category'] ?? ''))) { oa_fail('Category and amount are needed'); return; }
        $id = oa_insert('oa_expenses', ['owner_id' => $o, 'property_id' => isset($b['propertyId']) ? (int) $b['propertyId'] : null, 'category' => (string) $b['category'], 'amount' => $amt, 'date' => (string) ($b['date'] ?? date('Y-m-d')), 'note' => $b['note'] ?? null]);
        oa_json(['id' => $id], 201);
        return;
    }
    if ($m === 'DELETE' && preg_match('#^/expenses/(\d+)$#', $p, $x)) {
        oa_q('DELETE FROM oa_expenses WHERE id = ? AND owner_id = ?', [(int) $x[1], $o]);
        oa_json(['ok' => true]);
        return;
    }
    if ($m === 'GET' && $p === '/reports/pnl') {
        $month = preg_match('/^\d{4}-\d{2}$/', (string) ($q['month'] ?? '')) ? $q['month'] : date('Y-m');
        $from = "$month-01"; $to = date('Y-m-d', strtotime("$from +1 month"));
        $income = (float) (oa_one('SELECT SUM(amount) s FROM oa_payments WHERE owner_id = ? AND paid_on >= ? AND paid_on < ?', [$o, $from, $to])['s'] ?? 0);
        $cats = oa_all('SELECT category, SUM(amount) AS amount FROM oa_expenses WHERE owner_id = ? AND date >= ? AND date < ? GROUP BY category', [$o, $from, $to]);
        $exp = array_sum(array_column($cats, 'amount'));
        oa_json(['month' => $month, 'income' => $income, 'expenses' => $exp, 'profit' => $income - $exp, 'byCategory' => $cats]);
        return;
    }
    if ($m === 'GET' && $p === '/reports/expenses.csv') {
        header('Content-Type: text/csv');
        header('Content-Disposition: attachment; filename="expenses.csv"');
        $out = fopen('php://output', 'w');
        fputcsv($out, ['date', 'category', 'amount', 'property_id', 'note']);
        foreach (oa_all('SELECT date, category, amount, property_id, note FROM oa_expenses WHERE owner_id = ? ORDER BY date', [$o]) as $r) fputcsv($out, $r);
        return;
    }

    // ---- tasks: same records the app's Operations screen uses ----
    if ($m === 'GET' && $p === '/tasks') {
        $ts = array_map(fn($t) => ['id' => $t['id'], 'title' => $t['title'] ?? '', 'kind' => $t['kind'] ?? 'housekeeping', 'due' => substr((string) ($t['due'] ?? ''), 0, 10),
            'status' => ($t['status'] ?? 'open') === 'done' ? 'done' : 'open'], oa_records($o, 'ops_tasks'));
        usort($ts, fn($a, $b) => [$a['status'] === 'done', $a['due']] <=> [$b['status'] === 'done', $b['due']]);
        oa_json($ts);
        return;
    }
    if ($m === 'POST' && $p === '/tasks') {
        if (!trim((string) ($b['title'] ?? ''))) { oa_fail('Title is needed'); return; }
        $id = 't' . bin2hex(random_bytes(6));
        $pid = (string) ($b['propertyId'] ?? (oa_one('SELECT id FROM properties WHERE owner_id = ? ORDER BY id LIMIT 1', [$o])['id'] ?? ''));
        oa_record_put($o, 'ops_tasks', $id, ['title' => trim((string) $b['title']), 'propertyId' => $pid, 'kind' => (string) ($b['kind'] ?? 'housekeeping'),
            'due' => date('c', strtotime((string) (($b['due'] ?? '') ?: '+1 day'))), 'status' => 'open', 'priority' => 'normal', 'checklist' => []]);
        oa_json(['id' => $id], 201);
        return;
    }
    if ($m === 'PATCH' && preg_match('#^/tasks/([\w.-]{1,80})$#', $p, $x)) {
        $r = oa_one("SELECT data FROM oa_records WHERE owner_id = ? AND kind = 'ops_tasks' AND rid = ?", [$o, $x[1]]);
        if (!$r) { oa_fail('Task not found', 404); return; }
        $d = json_decode($r['data'], true);
        $d['status'] = ($b['status'] ?? '') === 'done' ? 'done' : 'open';
        oa_record_put($o, 'ops_tasks', $x[1], $d);
        oa_json(['ok' => true]);
        return;
    }

    // ---- reviews (existing table, read-only; replies stored in oa_review_replies) ----
    if ($m === 'GET' && $p === '/reviews') {
        oa_json(oa_all('SELECT r.id, r.property_id, p.title AS property, r.guest_name, r.rating AS stars, r.comment AS text, r.created_at, rr.reply AS owner_reply FROM reviews r JOIN properties p ON p.id = r.property_id LEFT JOIN oa_review_replies rr ON rr.review_id = r.id WHERE p.owner_id = ? AND r.is_approved = 1 ORDER BY r.id DESC', [$o]));
        return;
    }
    if ($m === 'POST' && preg_match('#^/reviews/(\d+)/reply$#', $p, $x)) {
        if (!oa_one('SELECT r.id FROM reviews r JOIN properties p ON p.id = r.property_id WHERE r.id = ? AND p.owner_id = ?', [(int) $x[1], $o])) { oa_fail('Review not found', 404); return; }
        oa_q('DELETE FROM oa_review_replies WHERE review_id = ?', [(int) $x[1]]);
        oa_insert('oa_review_replies', ['review_id' => (int) $x[1], 'owner_id' => $o, 'reply' => (string) ($b['reply'] ?? ''), 'created_at' => oa_now()]);
        oa_json(['ok' => true]);
        return;
    }

    // ---- calendar sync (import Airbnb/Booking.com iCal; no guest data stored) ----
    if ($m === 'GET' && $p === '/ical-feeds') { oa_json(oa_all('SELECT * FROM oa_ical_feeds WHERE owner_id = ?', [$o])); return; }
    if ($m === 'POST' && $p === '/ical-feeds') {
        $url = (string) ($b['url'] ?? '');
        $pid = (int) ($b['propertyId'] ?? 0);
        if (!preg_match('#^https://#', $url) || !oa_one('SELECT id FROM properties WHERE id = ? AND owner_id = ?', [$pid, $o])) { oa_fail('A https calendar link and your property are needed'); return; }
        $id = oa_insert('oa_ical_feeds', ['owner_id' => $o, 'property_id' => $pid, 'name' => (string) ($b['name'] ?? 'Calendar'), 'url' => $url]);
        oa_sync_feed($id);
        oa_json(oa_one('SELECT * FROM oa_ical_feeds WHERE id = ?', [$id]), 201);
        return;
    }
    if ($m === 'POST' && $p === '/ical-feeds/sync') {
        foreach (oa_all('SELECT id FROM oa_ical_feeds WHERE owner_id = ?', [$o]) as $f) oa_sync_feed((int) $f['id']);
        oa_json(oa_all('SELECT * FROM oa_ical_feeds WHERE owner_id = ?', [$o]));
        return;
    }
    if ($m === 'GET' && $p === '/blocked') { oa_json(oa_all('SELECT property_id, start, end FROM oa_blocked WHERE owner_id = ? AND end >= ?', [$o, date('Y-m-d')])); return; }

    oa_fail('Not found', 404);
}

function oa_session(int $uid, bool $token = true): array
{
    $u = oa_one('SELECT id, name, email, mobile FROM users WHERE id = ?', [$uid]);
    $sub = oa_one("SELECT plan, expires_at FROM subscriptions WHERE user_id = ? AND status = 'active' ORDER BY expires_at DESC LIMIT 1", [$uid]);
    $out = ['owner' => $u, 'plan' => $sub['plan'] ?? 'free', 'planExpires' => $sub['expires_at'] ?? null];
    if ($token) {
        oa_q('UPDATE users SET last_login_at = ? WHERE id = ?', [oa_now(), $uid]);
        $out['token'] = oa_issue_token($uid);
    }
    return $out;
}

function oa_dues(int $o): array
{
    $rows = oa_all("SELECT b.id, b.guest_name, b.guest_phone, b.check_in, b.amount, COALESCE((SELECT SUM(amount) FROM oa_payments x WHERE x.booking_id = b.id), 0) AS paid FROM oa_bookings b WHERE b.owner_id = ? AND b.status <> 'cancelled'", [$o]);
    return array_values(array_filter(array_map(fn($r) => $r + ['due' => (float) $r['amount'] - (float) $r['paid']], $rows), fn($r) => $r['due'] > 0));
}

function oa_sync_feed(int $id): void
{
    $f = oa_one('SELECT * FROM oa_ical_feeds WHERE id = ?', [$id]);
    $ctx = stream_context_create(['http' => ['timeout' => 15, 'user_agent' => 'TripInStays-Calendar/1.0']]);
    $ics = getenv('OA_SQLITE') ? (string) getenv('OA_TEST_ICS') : @file_get_contents($f['url'], false, $ctx);
    if (!$ics || strpos($ics, 'BEGIN:VCALENDAR') === false) {
        oa_q('UPDATE oa_ical_feeds SET error = ?, last_sync = ? WHERE id = ?', ['Could not read the calendar link', oa_now(), $id]);
        return;
    }
    oa_q('DELETE FROM oa_blocked WHERE feed_id = ?', [$id]);
    $n = 0;
    preg_match_all('/BEGIN:VEVENT(.*?)END:VEVENT/s', $ics, $ev);
    foreach ($ev[1] as $e) {
        if (preg_match('/DTSTART[^:]*:(\d{8})/', $e, $s) && preg_match('/DTEND[^:]*:(\d{8})/', $e, $d)) {
            oa_insert('oa_blocked', ['owner_id' => $f['owner_id'], 'property_id' => $f['property_id'], 'feed_id' => $id, 'start' => date('Y-m-d', strtotime($s[1])), 'end' => date('Y-m-d', strtotime($d[1]))]);
            $n++;
        }
    }
    oa_q('UPDATE oa_ical_feeds SET error = NULL, last_sync = ?, blocked = ? WHERE id = ?', [oa_now(), $n, $id]);
}

/** Creates the demo owner and one inactive sample property the first time. */
function oa_test_owner(): void
{
    $u = oa_one('SELECT id, role FROM users WHERE mobile LIKE ?', ['%' . OA_TEST_MOBILE]);
    if ($u && $u['role'] !== 'owner') return; // number belongs to someone else: do nothing
    $uid = $u ? (int) $u['id'] : oa_insert('users', ['role' => 'owner', 'name' => 'TripInStays Test Owner', 'email' => 'test-owner@tripinstays.com', 'mobile' => OA_TEST_MOBILE,
        'is_verified' => 1, 'is_active' => 1, 'created_at' => oa_now()]);
    oa_seed_test_owner($uid);
    if (oa_one('SELECT id FROM properties WHERE owner_id = ?', [$uid])) return;
    $type = oa_one('SELECT id FROM property_types ORDER BY id LIMIT 1');
    $city = oa_one('SELECT id FROM cities ORDER BY id LIMIT 1');
    if (!$type || !$city) return;
    oa_insert('properties', ['owner_id' => $uid, 'property_type_id' => $type['id'], 'city_id' => $city['id'], 'title' => 'Test Villa (demo, not public)', 'slug' => 'tis-test-owner-demo-villa',
        'price_per_night' => 8000, 'bedrooms' => 3, 'max_guests' => 8, 'status' => 'inactive', 'created_at' => oa_now()]);
}

/** otp_logs.otp_code is VARCHAR(10): store a 10-char keyed hash, never the code. */
function oa_otp_hash(string $phone, string $code): string
{
    return substr(hash_hmac('sha256', $phone . '|' . $code, defined('DB_PASS') ? (string) DB_PASS : 'oa'), 0, 10);
}
