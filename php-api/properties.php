<?php
declare(strict_types=1);

/**
 * Owners add and edit their listings from the app. Writes the site's own properties,
 * property_amenities and property_images tables, with the same rules as the web owner panel:
 * new and rejected listings go to admin approval ("pending"), images go through the site's
 * ImageService (same folders, thumbnails, WebP, S3), video is a YouTube/Vimeo link for Premium owners.
 */

const OA_PROP_TEXT = ['title', 'description', 'short_description', 'address', 'check_in_time', 'check_out_time', 'house_rules', 'refund_policy', 'location_guide'];
const OA_PROP_INT = ['property_type_id', 'city_id', 'bedrooms', 'bathrooms', 'max_guests'];
const OA_PROP_BOOL = ['has_pool', 'is_pet_friendly', 'is_luxury'];
const OA_TEST_SLUG_PREFIX = 'tis-test-owner-';

function oa_site_boot(): void
{
    if (getenv('OA_SQLITE') || class_exists('ImageService', false)) return;
    foreach (['core/Security.php', 'helpers/functions.php', 'helpers/StorageService.php', 'helpers/ImageService.php', 'helpers/VideoHelper.php'] as $f) {
        if (is_file(APP_PATH . '/' . $f)) require_once APP_PATH . '/' . $f;
    }
}
function oa_clean(string $s): string { return class_exists('Security', false) ? Security::sanitize($s) : trim(strip_tags($s)); }
function oa_img_url(?string $path): ?string
{
    if (!$path) return null;
    oa_site_boot();
    return function_exists('upload_url') ? upload_url($path) : '/uploads/' . ltrim($path, '/');
}
function oa_is_premium(int $o): bool
{
    return (bool) oa_one("SELECT id FROM subscriptions WHERE user_id = ? AND status = 'active' AND expires_at > ?", [$o, oa_now()]);
}
function oa_own_property(int $o, int $id): ?array
{
    return oa_one('SELECT * FROM properties WHERE id = ? AND owner_id = ?', [$id, $o]);
}
function oa_is_test_owner(int $o): bool
{
    return (bool) oa_one('SELECT id FROM users WHERE id = ? AND mobile LIKE ?', [$o, '%' . OA_TEST_MOBILE]);
}

function oa_prop_fields(array $b, int $o, bool $partial): array
{
    $d = [];
    foreach (OA_PROP_TEXT as $k) if (array_key_exists($k, $b)) $d[$k] = oa_clean((string) $b[$k]);
    foreach (OA_PROP_INT as $k) if (array_key_exists($k, $b)) $d[$k] = max(0, (int) $b[$k]);
    foreach (OA_PROP_BOOL as $k) if (array_key_exists($k, $b)) $d[$k] = $b[$k] ? 1 : 0;
    if (array_key_exists('price_per_night', $b)) $d['price_per_night'] = (float) $b['price_per_night'] ?: null;
    foreach (['latitude', 'longitude'] as $k) if (array_key_exists($k, $b)) $d[$k] = $b[$k] === null || $b[$k] === '' ? null : (float) $b[$k];
    if (array_key_exists('video_url', $b)) {
        $v = trim((string) $b['video_url']);
        oa_site_boot();
        $ok = $v !== '' && oa_is_premium($o) && (!class_exists('VideoHelper', false) || VideoHelper::parseEmbedUrl($v));
        $d['video_url'] = $ok ? oa_clean($v) : null;
    }
    if (!$partial) {
        foreach (['title', 'property_type_id', 'city_id'] as $k) if (empty($d[$k])) throw new InvalidArgumentException('Title, property type and city are needed');
    }
    return $d;
}

function oa_sync_amenities(int $pid, array $ids): void
{
    oa_q('DELETE FROM property_amenities WHERE property_id = ?', [$pid]);
    foreach (array_unique(array_map('intval', $ids)) as $a) if ($a > 0) oa_insert('property_amenities', ['property_id' => $pid, 'amenity_id' => $a]);
}

function oa_property_detail(int $o, int $id): ?array
{
    $p = oa_own_property($o, $id);
    if (!$p) return null;
    $p['amenity_ids'] = array_map('intval', array_column(oa_all('SELECT amenity_id FROM property_amenities WHERE property_id = ?', [$id]), 'amenity_id'));
    $p['images'] = array_map(fn($i) => ['id' => (int) $i['id'], 'url' => oa_img_url($i['medium_path'] ?: $i['path']), 'thumb' => oa_img_url($i['thumbnail_path'] ?: $i['path']), 'is_primary' => (int) $i['is_primary']],
        oa_all('SELECT * FROM property_images WHERE property_id = ? ORDER BY is_primary DESC, sort_order, id', [$id]));
    $p['can_add_video'] = oa_is_premium($o);
    return $p;
}

function oa_prop_routes(string $m, string $p, array $b, int $o): bool
{
    if ($m === 'GET' && $p === '/property-form') {
        oa_json([
            'types' => oa_all('SELECT id, name FROM property_types WHERE is_active = 1 ORDER BY sort_order, name'),
            'cities' => oa_all('SELECT id, name FROM cities WHERE is_active = 1 ORDER BY name'),
            'amenities' => oa_all('SELECT id, name, category FROM amenities WHERE is_active = 1 ORDER BY category, sort_order, name'),
            'canAddVideo' => oa_is_premium($o),
        ]);
        return true;
    }
    if ($m === 'GET' && preg_match('#^/properties/(\d+)$#', $p, $x)) {
        ($d = oa_property_detail($o, (int) $x[1])) ? oa_json($d) : oa_fail('Property not found', 404);
        return true;
    }
    if ($m === 'POST' && $p === '/properties') {
        try { $d = oa_prop_fields($b, $o, false); } catch (InvalidArgumentException $e) { oa_fail($e->getMessage()); return true; }
        if (oa_one('SELECT id FROM properties WHERE title = ? AND city_id = ?', [$d['title'], $d['city_id']])) { oa_fail('A property with this title already exists in this city.', 409); return true; }
        oa_site_boot();
        $test = oa_is_test_owner($o);
        $base = ($test ? OA_TEST_SLUG_PREFIX : '') . (function_exists('slugify') ? slugify($d['title']) : strtolower(preg_replace('/[^a-z0-9]+/i', '-', $d['title'])));
        $slug = $base;
        for ($i = 1; oa_one('SELECT id FROM properties WHERE slug = ?', [$slug]); $i++) $slug = "$base-$i";
        // Same as the web panel: listings wait for admin approval. The demo owner's listings never go public.
        $id = oa_insert('properties', $d + ['owner_id' => $o, 'slug' => $slug, 'status' => $test ? 'inactive' : 'pending', 'created_at' => oa_now()]);
        oa_sync_amenities($id, (array) ($b['amenity_ids'] ?? []));
        oa_json(oa_property_detail($o, $id), 201);
        return true;
    }
    if ($m === 'PATCH' && preg_match('#^/properties/(\d+)$#', $p, $x)) {
        $prop = oa_own_property($o, (int) $x[1]);
        if (!$prop) { oa_fail('Property not found', 404); return true; }
        $d = oa_prop_fields($b, $o, true);
        if (isset($d['title']) && $d['title'] === '') { oa_fail('Title is needed'); return true; }
        if ($prop['status'] === 'rejected') $d += ['status' => 'pending', 'rejection_reason' => null];
        if ($d) oa_q('UPDATE properties SET ' . implode(', ', array_map(fn($k) => "$k = ?", array_keys($d))) . ' WHERE id = ? AND owner_id = ?', [...array_values($d), (int) $x[1], $o]);
        if (array_key_exists('amenity_ids', $b)) oa_sync_amenities((int) $x[1], (array) $b['amenity_ids']);
        oa_json(oa_property_detail($o, (int) $x[1]));
        return true;
    }
    if ($m === 'POST' && preg_match('#^/properties/(\d+)/images$#', $p, $x)) {
        $pid = (int) $x[1];
        if (!oa_own_property($o, $pid)) { oa_fail('Property not found', 404); return true; }
        $files = $_FILES['images'] ?? null;
        if (!$files || empty($files['name'])) { oa_fail('Choose at least one photo'); return true; }
        oa_site_boot();
        $names = (array) $files['name'];
        $first = !oa_one('SELECT id FROM property_images WHERE property_id = ?', [$pid]);
        $order = (int) (oa_one('SELECT MAX(sort_order) m FROM property_images WHERE property_id = ?', [$pid])['m'] ?? 0);
        $added = 0;
        foreach ($names as $i => $name) {
            $file = ['name' => $name, 'type' => ((array) $files['type'])[$i] ?? '', 'tmp_name' => ((array) $files['tmp_name'])[$i] ?? '', 'error' => ((array) $files['error'])[$i] ?? 1, 'size' => ((array) $files['size'])[$i] ?? 0];
            $data = class_exists('ImageService', false) ? ImageService::processUpload($file, $pid) : (getenv('OA_SQLITE') ? ['filename' => $name, 'original_name' => $name, 'path' => "properties/$pid/$name"] : null);
            if (!$data) continue;
            oa_insert('property_images', $data + ['property_id' => $pid, 'is_primary' => $first ? 1 : 0, 'sort_order' => ++$order, 'created_at' => oa_now()]);
            $first = false;
            $added++;
        }
        $added ? oa_json(oa_property_detail($o, $pid), 201) : oa_fail('Photos could not be saved. Use JPG, PNG or WebP under the size limit.');
        return true;
    }
    if (preg_match('#^/properties/(\d+)/images/(\d+)(/primary)?$#', $p, $x)) {
        $pid = (int) $x[1];
        $img = oa_own_property($o, $pid) ? oa_one('SELECT * FROM property_images WHERE id = ? AND property_id = ?', [(int) $x[2], $pid]) : null;
        if (!$img) { oa_fail('Photo not found', 404); return true; }
        if ($m === 'POST' && !empty($x[3])) {
            oa_q('UPDATE property_images SET is_primary = 0 WHERE property_id = ?', [$pid]);
            oa_q('UPDATE property_images SET is_primary = 1 WHERE id = ?', [$img['id']]);
        } elseif ($m === 'DELETE') {
            oa_site_boot();
            if (class_exists('ImageService', false)) ImageService::deleteFiles($img);
            oa_q('DELETE FROM property_images WHERE id = ?', [$img['id']]);
            if ((int) $img['is_primary'] === 1) oa_q('UPDATE property_images SET is_primary = 1 WHERE property_id = ? ORDER BY sort_order LIMIT 1', [$pid]);
        } else {
            return false;
        }
        oa_json(oa_property_detail($o, $pid));
        return true;
    }
    return false;
}

/** Realistic demo data for the TripInStays test owner only. Runs once. Listings stay inactive (never public). */
function oa_seed_test_owner(int $uid): void
{
    if (oa_one("SELECT id FROM oa_records WHERE owner_id = ? AND kind = '_seed'", [$uid])) return;
    oa_insert('oa_records', ['owner_id' => $uid, 'kind' => '_seed', 'rid' => 'v1', 'data' => '{}', 'updated_at' => oa_now()]);
    $type = (int) (oa_one('SELECT id FROM property_types ORDER BY id LIMIT 1')['id'] ?? 0);
    $city = (int) (oa_one('SELECT id FROM cities ORDER BY id LIMIT 1')['id'] ?? 0);
    if (!$type || !$city) return;
    $props = [];
    foreach ([['Sunset Valley Villa (demo)', 12000, 4, 12, 1], ['Green Meadows Cottage (demo)', 6500, 2, 6, 0], ['Lakeview Farmhouse (demo)', 9000, 3, 10, 1]] as $k => [$t, $price, $bed, $g, $pool]) {
        $slug = OA_TEST_SLUG_PREFIX . 'demo-' . ($k + 1);
        $ex = oa_one('SELECT id FROM properties WHERE slug = ?', [$slug]);
        $props[] = $ex ? (int) $ex['id'] : oa_insert('properties', ['owner_id' => $uid, 'property_type_id' => $type, 'city_id' => $city, 'title' => $t, 'slug' => $slug,
            'short_description' => 'Demo listing for the TripInStays owner app.', 'description' => 'Private stay with garden, home-cooked food and caretaker on site. This is demo data.',
            'address' => 'Demo address', 'price_per_night' => $price, 'bedrooms' => $bed, 'bathrooms' => $bed, 'max_guests' => $g, 'has_pool' => $pool, 'status' => 'inactive', 'created_at' => oa_now()]);
    }
    $d = fn(int $days, string $t = '12:00:00') => date('Y-m-d', strtotime("$days days")) . ($t === '' ? '' : " $t");
    $guests = [['Rohan Mehta', '9800011101', 'website', 'new'], ['Priya Nair', '9800011102', 'whatsapp', 'contacted'], ['Karan Joshi', '9800011103', 'website', 'new'],
        ['Sneha Kulkarni', '9800011104', 'whatsapp', 'closed'], ['Amit Shah', '9800011105', 'website', 'contacted'], ['Neha Rao', '9800011106', 'whatsapp', 'new'],
        ['Vikram Singh', '9800011107', 'website', 'closed'], ['Ananya Iyer', '9800011108', 'whatsapp', 'contacted']];
    $leadIds = [];
    foreach ($guests as $k => [$n, $ph, $src, $st]) {
        $leadIds[$ph] = oa_insert('enquiries', ['property_id' => $props[$k % 3], 'owner_id' => $uid, 'guest_name' => $n, 'guest_mobile' => $ph, 'check_in_date' => $d(7 + $k * 3, ''),
            'check_out_date' => $d(9 + $k * 3, ''), 'guest_count' => 2 + $k % 5, 'message' => 'Is it available for these dates? Please share the price.', 'source' => $src, 'status' => $st,
            'otp_verified' => 1, 'contact_unlocked' => 1, 'created_at' => $d(-$k, '10:30:00')]);
    }
    $chats = [['9800011102', 'Priya Nair', [[0, 'Hi, is Sunset Valley free on 27-29 Dec for 6 people?'], [1, 'Hi Priya, yes it is free. ₹12,000 per night including breakfast.'], [0, 'Great, can you hold it till tomorrow?']]],
        ['9800011106', 'Neha Rao', [[0, 'Do you allow pets?'], [1, 'Yes, small pets are welcome. ₹500 cleaning charge.']]],
        ['9800011108', 'Ananya Iyer', [[0, 'Need a cottage for 4 adults this weekend'], [1, 'Green Meadows is free. Sharing photos now.'], [0, 'Looks lovely! What is the total for 2 nights?']]]];
    foreach ($chats as [$ph, $n, $msgs]) {
        foreach ($msgs as $i => [$out, $text]) {
            oa_insert('oa_messages', ['owner_id' => $uid, 'guest_phone' => '91' . $ph, 'guest_name' => $n, 'text' => $text, 'outgoing' => $out, 'status' => $out ? 'read' : 'received', 'created_at' => date('Y-m-d H:i:s', time() - 7200 + $i * 600)]);
        }
    }
    $bk = [[0, 'Sneha Kulkarni', '9800011104', -3, -1, 24000, 'checkedOut', [24000]], [1, 'Vikram Singh', '9800011107', -1, 2, 19500, 'checkedIn', [10000]],
        [0, 'Rahul Verma', '9800011109', 4, 6, 24000, 'confirmed', [8000]], [2, 'Meera Pillai', '9800011110', 10, 13, 27000, 'confirmed', [5000]], [1, 'Arjun Das', '9800011111', 18, 20, 13000, 'tentative', []]];
    foreach ($bk as [$pi, $n, $ph, $in, $outd, $amt, $st, $pays]) {
        $bid = oa_insert('oa_bookings', ['owner_id' => $uid, 'property_id' => $props[$pi], 'guest_name' => $n, 'guest_phone' => $ph, 'check_in' => $d($in, ''), 'check_out' => $d($outd, ''),
            'guests' => 4, 'amount' => $amt, 'status' => $st, 'created_at' => oa_now()]);
        foreach ($pays as $amount) oa_insert('oa_payments', ['owner_id' => $uid, 'booking_id' => $bid, 'amount' => $amount, 'method' => 'upi', 'paid_on' => $d(min($in, 0) - 2, '')]);
    }
    foreach ([['cleaning', 1800, -2], ['laundry', 900, -2], ['utilities', 4200, -6], ['salaries', 15000, -10], ['groceries', 3200, -1], ['maintenance', 2500, -4]] as $k => [$cat, $amt, $day]) {
        oa_insert('oa_expenses', ['owner_id' => $uid, 'property_id' => $props[$k % 3], 'category' => $cat, 'amount' => $amt, 'date' => $d($day, ''), 'note' => 'Demo']);
    }
    foreach ([['9800011102', 0, 'Call back about holding the dates'], ['9800011108', 1, 'Send total price for 2 nights'], ['9800011101', 2, 'Share villa photos']] as [$ph, $day, $note]) {
        oa_insert('oa_followups', ['owner_id' => $uid, 'enquiry_id' => $leadIds[$ph], 'due_at' => $d($day, '11:00:00'), 'note' => $note, 'status' => 'open', 'created_at' => oa_now()]);
    }
    foreach ([['Turnover cleaning after Sneha', 'housekeeping', 0], ['Fix geyser in room 2', 'maintenance', 1], ['Buy gas cylinder', 'staff', 2]] as $k => [$t, $kind, $day]) {
        oa_record_put($uid, 'ops_tasks', 'demo' . $k, ['title' => $t, 'propertyId' => (string) $props[$k % 3], 'kind' => $kind, 'due' => date('c', strtotime("$day days 10:00")), 'status' => 'open', 'priority' => 'normal', 'checklist' => []]);
    }
    foreach ([['Poha', 'breakfast', 'veg', 80], ['Veg thali', 'lunch', 'veg', 300], ['Chicken curry', 'dinner', 'nonVeg', 450], ['Masala chai', 'allDay', 'veg', 40]] as $k => [$n, $slot, $type, $price]) {
        oa_record_put($uid, 'menu', 'demo' . $k, ['name' => $n, 'propertyId' => (string) $props[0], 'slot' => $slot, 'type' => $type, 'priceInr' => $price, 'available' => true]);
    }
}
