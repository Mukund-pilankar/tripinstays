<?php
declare(strict_types=1);

/**
 * Owner data the app keeps as records (menu, stock, operations tasks, campaigns),
 * WhatsApp templates from Meta, and paid add-ons for owner plans (Razorpay, using the
 * site's own Razorpay keys from admin Settings). Guests never pay through TripInStays.
 */

const OA_RECORD_KINDS = ['menu', 'stock', 'ops_tasks', 'campaigns', 'policies', 'videos', 'catalog', 'orders', 'guidebook', 'deposits', 'settings'];
const OA_ADDONS = [
    'engage'  => ['Engage', 1499],
    'grow'    => ['Grow', 3999],
    'managed' => ['Managed', 7999],
];

function oa_more_migrate(): void
{
    $my = oa_db()->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql';
    $id = $my ? 'INT UNSIGNED AUTO_INCREMENT PRIMARY KEY' : 'INTEGER PRIMARY KEY AUTOINCREMENT';
    $end = $my ? ' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4' : '';
    oa_db()->exec("CREATE TABLE IF NOT EXISTS oa_records (id $id, owner_id INT NOT NULL, kind VARCHAR(30) NOT NULL, rid VARCHAR(80) NOT NULL, data TEXT NOT NULL, updated_at DATETIME NOT NULL)$end");
    oa_db()->exec("CREATE TABLE IF NOT EXISTS oa_addon_subs (id $id, owner_id INT NOT NULL, addon VARCHAR(20) NOT NULL, starts_at DATETIME NOT NULL, expires_at DATETIME NOT NULL, purchase_id INT NOT NULL)$end");
    oa_db()->exec("CREATE TABLE IF NOT EXISTS oa_purchases (id $id, owner_id INT NOT NULL, addon VARCHAR(20) NOT NULL, amount DECIMAL(10,2) NOT NULL, order_id VARCHAR(80) NOT NULL, pay_token VARCHAR(64) NOT NULL, payment_id VARCHAR(80) NULL, status VARCHAR(20) DEFAULT 'created', created_at DATETIME NOT NULL)$end");
}

// ---- records ----
function oa_records(int $o, string $kind): array
{
    return array_map(fn($r) => json_decode($r['data'], true) + ['id' => $r['rid']], oa_all('SELECT rid, data FROM oa_records WHERE owner_id = ? AND kind = ? ORDER BY id', [$o, $kind]));
}
function oa_record_put(int $o, string $kind, string $rid, array $data): void
{
    $data['id'] = $rid;
    $n = oa_q('UPDATE oa_records SET data = ?, updated_at = ? WHERE owner_id = ? AND kind = ? AND rid = ?', [json_encode($data), oa_now(), $o, $kind, $rid])->rowCount();
    if (!$n) oa_insert('oa_records', ['owner_id' => $o, 'kind' => $kind, 'rid' => $rid, 'data' => json_encode($data), 'updated_at' => oa_now()]);
}

// ---- Razorpay (site's keys) ----
function oa_rzp_keys(): array
{
    if (getenv('OA_SQLITE')) return ['rzp_test_key', 'secret'];
    require_once APP_PATH . '/models/SettingsModel.php';
    return [(string) SettingsModel::get('razorpay', 'key_id'), (string) SettingsModel::get('razorpay', 'key_secret')];
}
function oa_rzp_order(int $amountPaise, string $receipt): array
{
    if (getenv('OA_SQLITE')) return ['id' => 'order_test_' . $receipt];
    [$k, $s] = oa_rzp_keys();
    $ch = curl_init('https://api.razorpay.com/v1/orders');
    curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_POST => true, CURLOPT_USERPWD => "$k:$s", CURLOPT_TIMEOUT => 20,
        CURLOPT_HTTPHEADER => ['Content-Type: application/json'], CURLOPT_POSTFIELDS => json_encode(['amount' => $amountPaise, 'currency' => 'INR', 'receipt' => $receipt])]);
    $r = json_decode((string) curl_exec($ch), true) ?: [];
    curl_close($ch);
    return $r;
}

function oa_active_addons(int $o): array
{
    $out = [];
    foreach (oa_all('SELECT addon, MAX(expires_at) AS until FROM oa_addon_subs WHERE owner_id = ? AND expires_at > ? GROUP BY addon', [$o, oa_now()]) as $r) $out[$r['addon']] = $r['until'];
    return $out;
}

/** Public routes: the Razorpay checkout page and its verification. */
function oa_pay_public(string $m, string $p, array $b, array $q): bool
{
    if ($m === 'GET' && preg_match('#^/pay/([a-f0-9]{32})$#', $p, $x)) {
        $pu = oa_one('SELECT * FROM oa_purchases WHERE pay_token = ?', [$x[1]]);
        header('Content-Type: text/html; charset=utf-8');
        if (!$pu) { http_response_code(404); echo 'Payment link not found.'; return true; }
        [$key] = oa_rzp_keys();
        $name = OA_ADDONS[$pu['addon']][0] ?? $pu['addon'];
        $cfg = json_encode(['key' => $key, 'amount' => (int) round($pu['amount'] * 100), 'currency' => 'INR', 'name' => 'TripInStays', 'description' => "$name add-on, 1 month",
            'order_id' => $pu['order_id'], 'theme' => ['color' => '#002D62']]);
        $done = $pu['status'] === 'paid';
        echo '<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><title>TripInStays payment</title>'
            . '<style>body{font-family:Lato,Arial,sans-serif;background:#F3F7FB;color:#002D62;display:flex;align-items:center;justify-content:center;min-height:100vh;margin:0}'
            . '.c{background:#fff;border-radius:18px;padding:28px;max-width:360px;text-align:center;box-shadow:0 12px 32px rgba(0,45,98,.12)}button{background:#002D62;color:#fff;border:0;border-radius:999px;padding:12px 28px;font-weight:700;font-size:16px}</style></head><body><div class="c">'
            . '<h2>' . htmlspecialchars($name) . ' add-on</h2><p>₹' . number_format((float) $pu['amount']) . ' for 1 month. This is your TripInStays plan fee; guests never pay through TripInStays.</p>'
            . ($done ? '<p><b>Paid. Your add-on is active.</b></p>' : '<button id="b">Pay now</button><p id="m"></p>')
            . '</div>' . ($done ? '' : '<script src="https://checkout.razorpay.com/v1/checkout.js"></script><script>var c=' . $cfg . ';c.handler=function(r){fetch(location.pathname.replace(/\/pay\/.*/,"/pay/verify"),{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(r)}).then(function(x){return x.json()}).then(function(d){document.getElementById("m").textContent=d.ok?"Paid. Your add-on is active. You can go back to the app.":(d.error||"Could not verify payment")})};document.getElementById("b").onclick=function(){new Razorpay(c).open()};</script>')
            . '</body></html>';
        return true;
    }
    if ($m === 'POST' && $p === '/pay/verify') {
        $order = (string) ($b['razorpay_order_id'] ?? '');
        $pay = (string) ($b['razorpay_payment_id'] ?? '');
        [, $secret] = oa_rzp_keys();
        $pu = oa_one('SELECT * FROM oa_purchases WHERE order_id = ?', [$order]);
        if (!$pu || $secret === '' || !hash_equals(hash_hmac('sha256', "$order|$pay", $secret), (string) ($b['razorpay_signature'] ?? ''))) { oa_fail('Payment could not be verified', 400); return true; }
        if ($pu['status'] !== 'paid') {
            oa_q("UPDATE oa_purchases SET status = 'paid', payment_id = ? WHERE id = ?", [$pay, $pu['id']]);
            $from = oa_active_addons((int) $pu['owner_id'])[$pu['addon']] ?? oa_now();
            oa_insert('oa_addon_subs', ['owner_id' => $pu['owner_id'], 'addon' => $pu['addon'], 'starts_at' => oa_now(), 'expires_at' => date('Y-m-d H:i:s', strtotime("$from +1 month")), 'purchase_id' => $pu['id']]);
        }
        oa_json(['ok' => true]);
        return true;
    }
    return false;
}

function oa_more_routes(string $m, string $p, array $b, array $q, int $o): bool
{
    // records: GET /records/{kind}, PUT /records/{kind}/{id}, DELETE /records/{kind}/{id}
    if (preg_match('#^/records/([a-z_]+)(?:/([\w.-]{1,80}))?$#', $p, $x) && in_array($x[1], OA_RECORD_KINDS, true)) {
        if ($m === 'GET' && empty($x[2])) { oa_json(oa_records($o, $x[1])); return true; }
        if ($m === 'PUT' && !empty($x[2])) { oa_record_put($o, $x[1], $x[2], $b); oa_json(['ok' => true]); return true; }
        if ($m === 'DELETE' && !empty($x[2])) { oa_q('DELETE FROM oa_records WHERE owner_id = ? AND kind = ? AND rid = ?', [$o, $x[1], $x[2]]); oa_json(['ok' => true]); return true; }
    }

    // WhatsApp templates live at Meta, per connected WhatsApp Business account
    if ($p === '/wa/templates') {
        $nums = oa_all('SELECT * FROM oa_wa_numbers WHERE owner_id = ?', [$o]);
        if ($m === 'GET') {
            $out = [];
            foreach ($nums as $n) {
                $r = oa_wa_graph('GET', $n['waba_id'] . '/message_templates', ['fields' => 'id,name,language,status,category,components', 'limit' => 200], oa_wa_dec($n['token_enc']));
                foreach ($r['data'] ?? [] as $t) {
                    $body = '';
                    foreach ($t['components'] ?? [] as $c) if (($c['type'] ?? '') === 'BODY') $body = (string) ($c['text'] ?? '');
                    $out[] = ['id' => (string) $t['id'], 'name' => $t['name'], 'language' => $t['language'], 'status' => strtolower((string) $t['status']), 'category' => strtolower((string) $t['category']), 'body' => $body, 'numberId' => (string) $n['id']];
                }
            }
            oa_json($out);
            return true;
        }
        if ($m === 'POST') {
            $n = $nums[0] ?? null;
            if (!$n) { oa_fail('Connect a WhatsApp number first.'); return true; }
            $name = strtolower(preg_replace('/[^a-z0-9_]/i', '_', (string) ($b['name'] ?? '')));
            $body = trim((string) ($b['body'] ?? ''));
            if (!$name || !$body) { oa_fail('Template name and text are needed'); return true; }
            preg_match_all('/\{\{(\d+)\}\}/', $body, $vars);
            $comp = ['type' => 'BODY', 'text' => $body];
            if ($vars[1]) $comp['example'] = ['body_text' => [array_map(fn($i) => 'Sample' . $i, $vars[1])]];
            $r = oa_wa_graph('POST', $n['waba_id'] . '/message_templates', ['name' => $name, 'language' => (string) ($b['language'] ?? 'en'), 'category' => strtoupper((string) ($b['category'] ?? 'UTILITY')), 'components' => [$comp]], oa_wa_dec($n['token_enc']));
            isset($r['id']) ? oa_json(['id' => (string) $r['id'], 'status' => strtolower((string) ($r['status'] ?? 'pending'))], 201) : oa_fail('Meta: ' . ($r['error']['message'] ?? 'could not submit'), 422);
            return true;
        }
    }

    // Send a campaign: an approved template to everyone who has messaged this owner on WhatsApp
    if ($m === 'POST' && preg_match('#^/campaigns/([\w.-]{1,80})/send$#', $p, $x)) {
        $c = oa_one("SELECT data FROM oa_records WHERE owner_id = ? AND kind = 'campaigns' AND rid = ?", [$o, $x[1]]);
        $num = oa_one('SELECT * FROM oa_wa_numbers WHERE owner_id = ? ORDER BY id LIMIT 1', [$o]);
        if (!$c || !$num) { oa_fail($c ? 'Connect a WhatsApp number first.' : 'Campaign not found', $c ? 400 : 404); return true; }
        $data = json_decode($c['data'], true);
        $sent = 0;
        foreach (oa_all('SELECT guest_phone, MAX(guest_name) AS name FROM oa_messages WHERE owner_id = ? AND outgoing = 0 GROUP BY guest_phone', [$o]) as $g) {
            $params = [];
            for ($i = 0; $i < (int) ($data['variableCount'] ?? 0); $i++) $params[] = ['type' => 'text', 'text' => $i === 0 ? ($g['name'] ?: 'there') : (string) ($data['vars'][$i] ?? '')];
            $tpl = ['name' => (string) $data['templateName'], 'language' => ['code' => (string) ($data['language'] ?? 'en')]];
            if ($params) $tpl['components'] = [['type' => 'body', 'parameters' => $params]];
            $r = oa_wa_graph('POST', $num['phone_number_id'] . '/messages', ['messaging_product' => 'whatsapp', 'to' => $g['guest_phone'], 'type' => 'template', 'template' => $tpl], oa_wa_dec($num['token_enc']));
            if (isset($r['messages'][0]['id'])) {
                $sent++;
                oa_insert('oa_messages', ['owner_id' => $o, 'number_id' => $num['id'], 'guest_phone' => $g['guest_phone'], 'text' => '[campaign] ' . $data['name'], 'outgoing' => 1, 'status' => 'sent', 'wa_id' => $r['messages'][0]['id'], 'created_at' => oa_now()]);
            }
        }
        $data['status'] = 'sent';
        $data['sent'] = $sent;
        oa_record_put($o, 'campaigns', $x[1], $data);
        oa_json(['sent' => $sent]);
        return true;
    }

    // Plans: TripInStays Premium (site subscription) plus monthly add-ons
    if ($m === 'GET' && $p === '/plans') {
        $sub = oa_one("SELECT plan, expires_at FROM subscriptions WHERE user_id = ? AND status = 'active' AND expires_at > ? ORDER BY expires_at DESC LIMIT 1", [$o, oa_now()]);
        [$key] = oa_rzp_keys();
        $active = oa_active_addons($o);
        oa_json([
            'premium' => ['active' => (bool) $sub, 'expires' => $sub['expires_at'] ?? null, 'manageUrl' => getenv('OA_SQLITE') ? '/owner/subscription' : rtrim((string) (defined('SITE_URL') ? SITE_URL : ''), '/') . '/owner/subscription'],
            'paymentsReady' => $key !== '',
            'addons' => array_map(fn($id) => ['id' => $id, 'name' => OA_ADDONS[$id][0], 'monthlyPriceInr' => OA_ADDONS[$id][1], 'activeUntil' => $active[$id] ?? null], array_keys(OA_ADDONS)),
        ]);
        return true;
    }
    if ($m === 'POST' && $p === '/purchases') {
        $addon = (string) ($b['addOnId'] ?? '');
        if (!isset(OA_ADDONS[$addon])) { oa_fail('Unknown add-on'); return true; }
        [$key] = oa_rzp_keys();
        if ($key === '') { oa_fail('Online payment is not set up yet. Please contact TripInStays.', 503); return true; }
        $amount = OA_ADDONS[$addon][1];
        $order = oa_rzp_order($amount * 100, 'oa_' . $o . '_' . time());
        if (empty($order['id'])) { oa_fail('Could not start the payment. Try again.', 502); return true; }
        $tok = bin2hex(random_bytes(16));
        oa_insert('oa_purchases', ['owner_id' => $o, 'addon' => $addon, 'amount' => $amount, 'order_id' => $order['id'], 'pay_token' => $tok, 'status' => 'created', 'created_at' => oa_now()]);
        $base = getenv('OA_SQLITE') ? '' : rtrim((string) (defined('SITE_URL') ? SITE_URL : ''), '/');
        oa_json(['paymentLink' => $base . '/ownerapi/api/v1/pay/' . $tok], 201);
        return true;
    }
    return false;
}
