<?php
declare(strict_types=1);

/**
 * TripInStays owner-app API (PHP + MySQL).
 * Lives in public/ownerapi/ on the live site. Reads the site's own config
 * and Database class. Only ever writes to new oa_* tables, plus status/notes
 * on the owner's own enquiries and otp_logs rows (same as the site does).
 * Never takes bookings or payments: it only records what owners collect.
 */

function oa_db(): PDO
{
    static $pdo = null;
    if ($pdo) return $pdo;
    $sqlite = getenv('OA_SQLITE');
    if ($sqlite) {
        $pdo = new PDO('sqlite:' . $sqlite, null, null, [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]);
        return $pdo;
    }
    $root = getenv('OA_SITE_ROOT') ?: dirname(__DIR__, 2);
    if (!defined('APP_ROOT')) define('APP_ROOT', $root);
    require_once $root . '/config/config.php';
    require_once APP_PATH . '/core/Database.php';
    $pdo = Database::getInstance();
    $pdo->setAttribute(PDO::ATTR_DEFAULT_FETCH_MODE, PDO::FETCH_ASSOC);
    return $pdo;
}

function oa_q(string $sql, array $p = []): PDOStatement
{
    $s = oa_db()->prepare($sql);
    $s->execute($p);
    return $s;
}
function oa_all(string $sql, array $p = []): array { return oa_q($sql, $p)->fetchAll(); }
function oa_one(string $sql, array $p = []): ?array { $r = oa_q($sql, $p)->fetch(); return $r ?: null; }
function oa_insert(string $t, array $d): int
{
    $cols = array_keys($d);
    oa_q("INSERT INTO $t (" . implode(',', $cols) . ') VALUES (' . implode(',', array_fill(0, count($cols), '?')) . ')', array_values($d));
    return (int) oa_db()->lastInsertId();
}
function oa_now(): string { return date('Y-m-d H:i:s'); }

/** Creates the oa_* tables if missing. Never touches existing tables. */
function oa_migrate(): void
{
    $my = oa_db()->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql';
    $id = $my ? 'INT UNSIGNED AUTO_INCREMENT PRIMARY KEY' : 'INTEGER PRIMARY KEY AUTOINCREMENT';
    $end = $my ? ' ENGINE=InnoDB DEFAULT CHARSET=utf8mb4' : '';
    $t = [
        "oa_tokens (token VARCHAR(64) PRIMARY KEY, user_id INT NOT NULL, created_at DATETIME NOT NULL)",
        "oa_messages (id $id, owner_id INT NOT NULL, guest_phone VARCHAR(20) NOT NULL, guest_name VARCHAR(150) NULL, text TEXT NOT NULL, outgoing TINYINT NOT NULL DEFAULT 0, status VARCHAR(20) DEFAULT 'sent', created_at DATETIME NOT NULL)",
        "oa_bookings (id $id, owner_id INT NOT NULL, property_id INT NULL, enquiry_id INT NULL, guest_name VARCHAR(150) NOT NULL, guest_phone VARCHAR(20) NULL, check_in DATE NOT NULL, check_out DATE NOT NULL, guests INT DEFAULT 1, amount DECIMAL(12,2) DEFAULT 0, status VARCHAR(20) DEFAULT 'confirmed', notes TEXT NULL, created_at DATETIME NOT NULL)",
        "oa_payments (id $id, owner_id INT NOT NULL, booking_id INT NOT NULL, amount DECIMAL(12,2) NOT NULL, method VARCHAR(30) DEFAULT 'cash', paid_on DATE NOT NULL, note VARCHAR(255) NULL)",
        "oa_expenses (id $id, owner_id INT NOT NULL, property_id INT NULL, category VARCHAR(50) NOT NULL, amount DECIMAL(12,2) NOT NULL, date DATE NOT NULL, note VARCHAR(255) NULL)",
        "oa_tasks (id $id, owner_id INT NOT NULL, property_id INT NULL, title VARCHAR(255) NOT NULL, kind VARCHAR(30) DEFAULT 'other', due DATE NULL, status VARCHAR(20) DEFAULT 'open', created_at DATETIME NOT NULL)",
        "oa_ical_feeds (id $id, owner_id INT NOT NULL, property_id INT NOT NULL, name VARCHAR(100) NOT NULL, url VARCHAR(500) NOT NULL, last_sync DATETIME NULL, error VARCHAR(255) NULL, blocked INT DEFAULT 0)",
        "oa_blocked (id $id, owner_id INT NOT NULL, property_id INT NOT NULL, feed_id INT NULL, start DATE NOT NULL, end DATE NOT NULL)",
        "oa_review_replies (review_id INT PRIMARY KEY, owner_id INT NOT NULL, reply TEXT NOT NULL, created_at DATETIME NOT NULL)",
    ];
    foreach ($t as $sql) oa_db()->exec("CREATE TABLE IF NOT EXISTS $sql$end");
}

function oa_json($data, int $code = 200): void
{
    http_response_code($code);
    header('Content-Type: application/json');
    echo json_encode($data);
}
function oa_fail(string $msg, int $code = 400): void { oa_json(['error' => $msg], $code); }

function oa_phone(string $p): string
{
    $d = preg_replace('/\D/', '', $p);
    return strlen($d) > 10 ? substr($d, -10) : $d;
}

/** Owner from bearer token, or null. */
function oa_auth(?string $header): ?array
{
    if (!$header || !preg_match('/Bearer\s+(\S+)/', $header, $m)) return null;
    $row = oa_one('SELECT u.* FROM oa_tokens t JOIN users u ON u.id = t.user_id WHERE t.token = ?', [hash('sha256', $m[1])]);
    return ($row && (int) $row['is_active'] === 1) ? $row : null;
}

function oa_issue_token(int $userId): string
{
    $tok = bin2hex(random_bytes(24));
    oa_insert('oa_tokens', ['token' => hash('sha256', $tok), 'user_id' => $userId, 'created_at' => oa_now()]);
    return $tok;
}

function oa_send_sms(string $mobile, string $msg): bool
{
    if (getenv('OA_SQLITE')) return true;
    require_once APP_PATH . '/helpers/SmsService.php';
    return SmsService::send($mobile, $msg);
}
