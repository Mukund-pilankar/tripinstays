<?php
declare(strict_types=1);

/**
 * Owner panel pages for the owner-app features (bookings register, money, tasks,
 * messages, calendar sync, review replies). Same login and layout as the rest of
 * the owner panel. Data comes from /ownerapi (new oa_* tables only).
 */
class OwnerToolsController extends Controller
{
    private const PAGES = [
        'bookings' => ['Bookings', 'Record stays you take directly and the payments you collect. TripInStays takes no booking, payment or commission.'],
        'money'    => ['Money', 'Expenses and monthly profit across your properties.'],
        'tasks'    => ['Tasks', 'Cleaning, maintenance and to-dos.'],
        'messages' => ['Messages', 'Message guests on WhatsApp and keep a log.'],
        'calendar' => ['Calendar Sync', 'Block dates booked on Airbnb, Booking.com or MakeMyTrip.'],
        'reviews'  => ['Review Replies', 'Reply to reviews on your listings.'],
    ];

    public function bookings(): void { $this->page('bookings'); }
    public function money(): void { $this->page('money'); }
    public function tasks(): void { $this->page('tasks'); }
    public function messages(): void { $this->page('messages'); }
    public function calendar(): void { $this->page('calendar'); }
    public function reviews(): void { $this->page('reviews'); }

    private function page(string $key): void
    {
        [$title, $sub] = self::PAGES[$key];
        $this->view('owner/tools/page', [
            'section'      => $key,
            'apiToken'     => $this->apiToken((int) current_user()['id']),
            'pageTitle'    => $title,
            'pageSubtitle' => $sub,
        ], 'owner');
    }

    /** One API token per login session, stored hashed in oa_tokens. */
    private function apiToken(int $userId): string
    {
        $tok = Session::get('oa_api_token');
        if (is_string($tok) && Session::get('oa_api_user') === $userId) {
            return $tok;
        }
        $tok = bin2hex(random_bytes(24));
        Database::query('INSERT INTO oa_tokens (token, user_id, created_at) VALUES (?, ?, NOW())', [hash('sha256', $tok), $userId]);
        Session::set('oa_api_token', $tok);
        Session::set('oa_api_user', $userId);
        return $tok;
    }
}
