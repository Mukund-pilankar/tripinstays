<?php
declare(strict_types=1);

/**
 * WhatsApp Business connection (Meta Cloud API, Embedded Signup with coexistence).
 * Owners keep using the WhatsApp Business app on their phone; chats sync here through the webhook.
 * Meta keys are read from config/whatsapp.php on the server (never in the repo).
 */

const OA_WA_MAX_NUMBERS = 5;

function oa_wa_cfg(): array
{
    static $c = null;
    if ($c !== null) return $c;
    $file = getenv('OA_WA_CONFIG') ?: (defined('APP_ROOT') ? APP_ROOT . '/config/whatsapp.php' : '');
    $c = ($file && is_file($file)) ? (array) require $file : [];
    $c += ['app_id' => '', 'app_secret' => '', 'config_id' => '', 'verify_token' => '', 'graph_version' => 'v21.0'];
    return $c;
}
function oa_wa_ready(): bool { $c = oa_wa_cfg(); return $c['app_id'] !== '' && $c['app_secret'] !== '' && $c['config_id'] !== ''; }

function oa_wa_migrate(): void
{
    $my = oa_db()->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql';
    $id = $my ? 'INT UNSIGNED AUTO_INCREMENT PRIMARY KEY' : 'INTEGER PRIMARY KEY AUTOINCREMENT';
    oa_db()->exec("CREATE TABLE IF NOT EXISTS oa_wa_numbers (id $id, owner_id INT NOT NULL, waba_id VARCHAR(40) NOT NULL, phone_number_id VARCHAR(40) NOT NULL UNIQUE, display_phone VARCHAR(30) NULL, verified_name VARCHAR(150) NULL, token_enc TEXT NOT NULL, status VARCHAR(20) DEFAULT 'connected', created_at DATETIME NOT NULL)" . ($my ? ' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4' : ''));
    $cols = $my ? array_column(oa_all('SHOW COLUMNS FROM oa_messages'), 'Field') : array_column(oa_all('PRAGMA table_info(oa_messages)'), 'name');
    if (!in_array('number_id', $cols, true)) oa_db()->exec('ALTER TABLE oa_messages ADD COLUMN number_id INT NULL');
    if (!in_array('wa_id', $cols, true)) oa_db()->exec('ALTER TABLE oa_messages ADD COLUMN wa_id VARCHAR(120) NULL');
}

// ---- token encryption (key derived from the Meta app secret) ----
function oa_wa_key(): string { return hash('sha256', 'oa-wa|' . oa_wa_cfg()['app_secret'], true); }
function oa_wa_enc(string $plain): string
{
    $iv = random_bytes(12);
    $ct = openssl_encrypt($plain, 'aes-256-gcm', oa_wa_key(), OPENSSL_RAW_DATA, $iv, $tag);
    return base64_encode($iv . $tag . $ct);
}
function oa_wa_dec(string $enc): string
{
    $raw = base64_decode($enc);
    return (string) openssl_decrypt(substr($raw, 28), 'aes-256-gcm', oa_wa_key(), OPENSSL_RAW_DATA, substr($raw, 0, 12), substr($raw, 12, 16));
}

/** Calls the Graph API. Tests can stub it with OA_WA_FAKE. */
function oa_wa_graph(string $method, string $path, array $params = [], ?string $token = null): array
{
    if (getenv('OA_SQLITE')) return oa_wa_fake($method, $path, $params);
    $url = 'https://graph.facebook.com/' . oa_wa_cfg()['graph_version'] . '/' . ltrim($path, '/');
    $ch = curl_init();
    $headers = $token ? ['Authorization: Bearer ' . $token] : [];
    if ($method === 'GET') {
        $url .= ($params ? '?' . http_build_query($params) : '');
    } else {
        curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($params));
        $headers[] = 'Content-Type: application/json';
        curl_setopt($ch, CURLOPT_CUSTOMREQUEST, $method);
    }
    curl_setopt_array($ch, [CURLOPT_URL => $url, CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 20, CURLOPT_HTTPHEADER => $headers]);
    $res = json_decode((string) curl_exec($ch), true) ?: [];
    curl_close($ch);
    return $res;
}
function oa_wa_fake(string $method, string $path, array $params): array
{
    if (str_contains($path, 'oauth/access_token')) return ($params['code'] ?? '') === 'good' ? ['access_token' => 'TOKEN123'] : ['error' => ['message' => 'bad code']];
    if (str_contains($path, 'subscribed_apps')) return ['success' => true];
    if (str_ends_with($path, '/message_templates')) return $method === 'GET' ? ['data' => [['id' => 'tp1', 'name' => 'stay_offer', 'language' => 'en', 'status' => 'APPROVED', 'category' => 'MARKETING', 'components' => [['type' => 'BODY', 'text' => 'Hi {{1}}, 10% off this month!']]]]] : ['id' => 'tp2', 'status' => 'PENDING'];
    if (str_ends_with($path, '/messages')) return ['messages' => [['id' => 'wamid.out1']]];
    return ['display_phone_number' => '+91 98200 00000', 'verified_name' => 'Sea View Villa'];
}

/** Routes that need no owner login: Meta's webhook. Returns true when handled. */
function oa_wa_public(string $m, string $p, array $q): bool
{
    if ($p !== '/wa/webhook') return false;
    if ($m === 'GET') {
        $ok = ($q['hub_mode'] ?? '') === 'subscribe' && oa_wa_cfg()['verify_token'] !== '' && hash_equals(oa_wa_cfg()['verify_token'], (string) ($q['hub_verify_token'] ?? ''));
        http_response_code($ok ? 200 : 403);
        echo $ok ? (string) ($q['hub_challenge'] ?? '') : 'forbidden';
        return true;
    }
    $raw = (string) ($GLOBALS['oa_raw_body'] ?? '');
    $sig = (string) ($_SERVER['HTTP_X_HUB_SIGNATURE_256'] ?? '');
    if (oa_wa_cfg()['app_secret'] === '' || !hash_equals('sha256=' . hash_hmac('sha256', $raw, oa_wa_cfg()['app_secret']), $sig)) { oa_fail('Bad signature', 401); return true; }
    oa_wa_ingest(json_decode($raw, true) ?: []);
    oa_run_followups();
    oa_json(['ok' => true]);
    return true;
}

function oa_wa_ingest(array $payload): void
{
    foreach ($payload['entry'] ?? [] as $entry) {
        foreach ($entry['changes'] ?? [] as $ch) {
            $v = $ch['value'] ?? [];
            $num = oa_one('SELECT * FROM oa_wa_numbers WHERE phone_number_id = ?', [(string) ($v['metadata']['phone_number_id'] ?? '')]);
            if (!$num) continue;
            $names = [];
            foreach ($v['contacts'] ?? [] as $c) $names[(string) $c['wa_id']] = $c['profile']['name'] ?? null;
            $field = $ch['field'] ?? 'messages';
            // Guest -> owner (messages) and owner's replies from the WhatsApp Business app (smb_message_echoes).
            $list = $field === 'smb_message_echoes' ? ($v['message_echoes'] ?? []) : ($v['messages'] ?? []);
            foreach ($list as $msg) {
                $out = $field === 'smb_message_echoes';
                $guest = preg_replace('/\D/', '', (string) ($out ? ($msg['to'] ?? '') : ($msg['from'] ?? '')));
                if (!$guest || oa_one('SELECT id FROM oa_messages WHERE wa_id = ?', [(string) $msg['id']])) continue;
                oa_insert('oa_messages', ['owner_id' => $num['owner_id'], 'number_id' => $num['id'], 'guest_phone' => $guest, 'guest_name' => $names[$guest] ?? null,
                    'text' => oa_wa_text($msg), 'outgoing' => $out ? 1 : 0, 'status' => $out ? 'sent' : 'received', 'wa_id' => (string) $msg['id'],
                    'created_at' => date('Y-m-d H:i:s', (int) ($msg['timestamp'] ?? time()))]);
                if (!$out) oa_lead_from_chat((int) $num['owner_id'], $guest, $names[$guest] ?? null, null, oa_wa_text($msg));
            }
            foreach ($v['statuses'] ?? [] as $s) {
                oa_q('UPDATE oa_messages SET status = ? WHERE wa_id = ?', [(string) $s['status'], (string) $s['id']]);
            }
        }
    }
}
function oa_wa_text(array $msg): string
{
    $t = $msg['type'] ?? 'text';
    return match ($t) {
        'text' => (string) ($msg['text']['body'] ?? ''),
        'image', 'video', 'document', 'audio', 'sticker' => '[' . $t . ']' . (isset($msg[$t]['caption']) ? ' ' . $msg[$t]['caption'] : ''),
        'location' => '[location] ' . ($msg['location']['latitude'] ?? '') . ',' . ($msg['location']['longitude'] ?? ''),
        'button' => (string) ($msg['button']['text'] ?? '[button]'),
        'interactive' => (string) ($msg['interactive']['button_reply']['title'] ?? $msg['interactive']['list_reply']['title'] ?? '[reply]'),
        default => '[' . $t . ']',
    };
}

/** Owner routes. Returns true when handled. */
function oa_wa_owner(string $m, string $p, array $b, int $o): bool
{
    if ($m === 'GET' && $p === '/wa/config') {
        $c = oa_wa_cfg();
        oa_json(['ready' => oa_wa_ready(), 'appId' => $c['app_id'], 'configId' => $c['config_id'], 'graphVersion' => $c['graph_version']]);
        return true;
    }
    if ($m === 'GET' && $p === '/wa/numbers') {
        oa_json(oa_all('SELECT id, waba_id, phone_number_id, display_phone, verified_name, status, created_at FROM oa_wa_numbers WHERE owner_id = ? ORDER BY id', [$o]));
        return true;
    }
    if ($m === 'POST' && $p === '/wa/connect') {
        if (!oa_wa_ready()) { oa_fail('WhatsApp connection is not set up on the server yet.', 503); return true; }
        $waba = preg_replace('/\D/', '', (string) ($b['wabaId'] ?? ''));
        $pnid = preg_replace('/\D/', '', (string) ($b['phoneNumberId'] ?? ''));
        if (!$waba || !$pnid || empty($b['code'])) { oa_fail('Signup did not finish. Please try again.'); return true; }
        if ((int) oa_one('SELECT COUNT(*) c FROM oa_wa_numbers WHERE owner_id = ?', [$o])['c'] >= OA_WA_MAX_NUMBERS) { oa_fail('You can connect up to ' . OA_WA_MAX_NUMBERS . ' numbers.'); return true; }
        $other = oa_one('SELECT owner_id FROM oa_wa_numbers WHERE phone_number_id = ?', [$pnid]);
        if ($other && (int) $other['owner_id'] !== $o) { oa_fail('This number is connected to another account.', 409); return true; }
        $c = oa_wa_cfg();
        $tok = oa_wa_graph('GET', 'oauth/access_token', ['client_id' => $c['app_id'], 'client_secret' => $c['app_secret'], 'code' => (string) $b['code']]);
        if (empty($tok['access_token'])) { oa_fail('Meta did not accept the signup: ' . ($tok['error']['message'] ?? 'unknown error'), 502); return true; }
        $token = (string) $tok['access_token'];
        oa_wa_graph('POST', "$waba/subscribed_apps", [], $token);
        $info = oa_wa_graph('GET', $pnid, ['fields' => 'display_phone_number,verified_name'], $token);
        oa_q('DELETE FROM oa_wa_numbers WHERE phone_number_id = ?', [$pnid]);
        $id = oa_insert('oa_wa_numbers', ['owner_id' => $o, 'waba_id' => $waba, 'phone_number_id' => $pnid, 'display_phone' => $info['display_phone_number'] ?? null,
            'verified_name' => $info['verified_name'] ?? null, 'token_enc' => oa_wa_enc($token), 'status' => 'connected', 'created_at' => oa_now()]);
        oa_json(['id' => $id, 'display_phone' => $info['display_phone_number'] ?? null], 201);
        return true;
    }
    if ($m === 'DELETE' && preg_match('#^/wa/numbers/(\d+)$#', $p, $x)) {
        oa_q('DELETE FROM oa_wa_numbers WHERE id = ? AND owner_id = ?', [(int) $x[1], $o]);
        oa_json(['ok' => true]);
        return true;
    }
    return false;
}

/** Sends through the owner's connected number. Returns [wa message id, error]. */
function oa_wa_send(int $o, string $guest, string $text, ?int $numberId): array
{
    $num = $numberId ? oa_one('SELECT * FROM oa_wa_numbers WHERE id = ? AND owner_id = ?', [$numberId, $o])
        : (oa_one('SELECT n.* FROM oa_messages m JOIN oa_wa_numbers n ON n.id = m.number_id WHERE m.owner_id = ? AND m.guest_phone = ? ORDER BY m.id DESC LIMIT 1', [$o, $guest])
            ?? oa_one('SELECT * FROM oa_wa_numbers WHERE owner_id = ? ORDER BY id LIMIT 1', [$o]));
    if (!$num) return [null, null, null];
    $to = strlen($guest) === 10 ? '91' . $guest : $guest;
    $r = oa_wa_graph('POST', $num['phone_number_id'] . '/messages', ['messaging_product' => 'whatsapp', 'to' => $to, 'type' => 'text', 'text' => ['body' => $text]], oa_wa_dec($num['token_enc']));
    $err = $r['error']['message'] ?? null;
    if (($r['error']['code'] ?? 0) == 131047) $err = 'More than 24 hours since the guest last wrote. Send from your WhatsApp Business app or use an approved template.';
    return [$r['messages'][0]['id'] ?? null, $err, (int) $num['id']];
}

// ---- WhatsApp chats -> leads (site's enquiries table) and follow-ups ----

function oa_fu_migrate(): void
{
    $my = oa_db()->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql';
    $id = $my ? 'INT UNSIGNED AUTO_INCREMENT PRIMARY KEY' : 'INTEGER PRIMARY KEY AUTOINCREMENT';
    oa_db()->exec("CREATE TABLE IF NOT EXISTS oa_followups (id $id, owner_id INT NOT NULL, enquiry_id INT NOT NULL, due_at DATETIME NOT NULL, note VARCHAR(255) NULL, auto_text TEXT NULL, status VARCHAR(20) DEFAULT 'open', sent_at DATETIME NULL, created_at DATETIME NOT NULL)" . ($my ? ' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4' : ''));
}

/** Lead id for this owner and guest number, or null. Matches on the last 10 digits. */
function oa_lead_for(int $o, string $phone): ?int
{
    $r = oa_one('SELECT id FROM enquiries WHERE owner_id = ? AND guest_mobile LIKE ? ORDER BY id DESC LIMIT 1', [$o, '%' . substr($phone, -10)]);
    return $r ? (int) $r['id'] : null;
}

/** Saves a chat as a lead in the site's enquiries table (shows in Enquiries too). */
function oa_lead_from_chat(int $o, string $phone, ?string $name, ?int $propertyId, string $message = ''): ?int
{
    if ($id = oa_lead_for($o, $phone)) return $id;
    $prop = $propertyId ? oa_one('SELECT id FROM properties WHERE id = ? AND owner_id = ?', [$propertyId, $o]) : oa_one('SELECT id FROM properties WHERE owner_id = ? ORDER BY id LIMIT 1', [$o]);
    if (!$prop) return null;
    return oa_insert('enquiries', ['property_id' => $prop['id'], 'owner_id' => $o, 'guest_name' => $name ?: ('WhatsApp ' . substr($phone, -10)), 'guest_mobile' => substr($phone, -10),
        'message' => mb_substr($message, 0, 1000), 'source' => 'whatsapp', 'status' => 'new', 'otp_verified' => 1, 'contact_unlocked' => 1, 'created_at' => oa_now()]);
}

/** Sends due automatic follow-ups. Only inside WhatsApp's 24-hour window; otherwise asks the owner to follow up by hand. */
function oa_run_followups(?int $owner = null): void
{
    $rows = oa_all("SELECT f.*, e.guest_mobile FROM oa_followups f JOIN enquiries e ON e.id = f.enquiry_id WHERE f.status = 'open' AND f.auto_text IS NOT NULL AND f.auto_text <> '' AND f.due_at <= ?" . ($owner ? ' AND f.owner_id = ' . (int) $owner : '') . ' LIMIT 50', [oa_now()]);
    foreach ($rows as $f) {
        $o = (int) $f['owner_id'];
        $last = oa_one('SELECT guest_phone, MAX(created_at) AS at FROM oa_messages WHERE owner_id = ? AND outgoing = 0 AND guest_phone LIKE ? GROUP BY guest_phone ORDER BY at DESC LIMIT 1', [$o, '%' . substr((string) $f['guest_mobile'], -10)]);
        if (!$last || strtotime((string) $last['at']) < time() - 86400 + 300) { oa_q("UPDATE oa_followups SET status = 'manual' WHERE id = ?", [$f['id']]); continue; }
        [$waId, $err, $numId] = oa_wa_send($o, $last['guest_phone'], (string) $f['auto_text'], null);
        if (!$waId) { oa_q("UPDATE oa_followups SET status = 'manual' WHERE id = ?", [$f['id']]); continue; }
        oa_insert('oa_messages', ['owner_id' => $o, 'number_id' => $numId, 'guest_phone' => $last['guest_phone'], 'text' => $f['auto_text'], 'outgoing' => 1, 'status' => 'sent', 'wa_id' => $waId, 'created_at' => oa_now()]);
        oa_q("UPDATE oa_followups SET status = 'sent', sent_at = ? WHERE id = ?", [oa_now(), $f['id']]);
    }
}

function oa_fu_routes(string $m, string $p, array $b, array $q, int $o): bool
{
    if ($m === 'POST' && preg_match('#^/wa/conversations/(\d+)/lead$#', $p, $x)) {
        $name = oa_one('SELECT MAX(guest_name) n, MIN(text) t FROM oa_messages WHERE owner_id = ? AND guest_phone = ?', [$o, $x[1]]);
        $id = oa_lead_from_chat($o, $x[1], ($b['name'] ?? '') ?: ($name['n'] ?? null), isset($b['propertyId']) ? (int) $b['propertyId'] : null, (string) ($name['t'] ?? ''));
        $id ? oa_json(['leadId' => $id], 201) : oa_fail('Add a property first, then save leads.');
        return true;
    }
    if ($m === 'GET' && $p === '/followups') {
        oa_run_followups($o);
        $all = ($q['scope'] ?? '') === 'all';
        oa_json(oa_all('SELECT f.id, f.enquiry_id, f.due_at, f.note, f.auto_text, f.status, f.sent_at, e.guest_name, e.guest_mobile, e.status AS lead_status FROM oa_followups f JOIN enquiries e ON e.id = f.enquiry_id WHERE f.owner_id = ?'
            . ($all ? '' : " AND f.status IN ('open','manual')") . ' ORDER BY f.due_at LIMIT 500', [$o]));
        return true;
    }
    if ($m === 'POST' && preg_match('#^/leads/(\d+)/followups$#', $p, $x)) {
        if (!oa_one('SELECT id FROM enquiries WHERE id = ? AND owner_id = ?', [(int) $x[1], $o])) { oa_fail('Lead not found', 404); return true; }
        $due = strtotime((string) ($b['dueAt'] ?? ''));
        if (!$due) { oa_fail('Pick a follow-up date and time'); return true; }
        $id = oa_insert('oa_followups', ['owner_id' => $o, 'enquiry_id' => (int) $x[1], 'due_at' => date('Y-m-d H:i:s', $due), 'note' => $b['note'] ?? null,
            'auto_text' => trim((string) ($b['autoText'] ?? '')) ?: null, 'status' => 'open', 'created_at' => oa_now()]);
        oa_json(['id' => $id], 201);
        return true;
    }
    if ($m === 'PATCH' && preg_match('#^/followups/(\d+)$#', $p, $x)) {
        oa_q('UPDATE oa_followups SET status = ? WHERE id = ? AND owner_id = ?', [($b['status'] ?? '') === 'open' ? 'open' : 'done', (int) $x[1], $o]);
        oa_json(['ok' => true]);
        return true;
    }
    return false;
}
