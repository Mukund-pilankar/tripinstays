<?php
$user = current_user();
$navItems = [
    ['section' => 'Main'],
    ['key' => 'dashboard', 'url' => 'owner/property-os', 'icon' => 'bi-speedometer2', 'label' => 'Property OS'],
    ['key' => 'properties', 'url' => 'owner/properties', 'icon' => 'bi-buildings', 'label' => 'Properties'],
    ['key' => 'leads', 'url' => 'owner/leads', 'icon' => 'bi-people', 'label' => 'Enquiries'],
    ['key' => 'property-os', 'url' => 'owner/property-os', 'icon' => 'bi-box-arrow-up-right', 'label' => 'Open Property OS'],
    ['key' => 'analytics', 'url' => 'owner/analytics', 'icon' => 'bi-bar-chart-line', 'label' => 'Analytics'],
    ['section' => 'Manage'],
    ['key' => 'bookings', 'url' => 'owner/bookings', 'icon' => 'bi-calendar-check', 'label' => 'Bookings'],
    ['key' => 'money', 'url' => 'owner/money', 'icon' => 'bi-wallet2', 'label' => 'Money'],
    ['key' => 'tasks', 'url' => 'owner/tasks', 'icon' => 'bi-check2-square', 'label' => 'Tasks'],
    ['key' => 'messages', 'url' => 'owner/messages', 'icon' => 'bi-whatsapp', 'label' => 'Messages'],
    ['key' => 'calendar', 'url' => 'owner/calendar', 'icon' => 'bi-calendar2-range', 'label' => 'Calendar Sync'],
    ['key' => 'reviews', 'url' => 'owner/reviews', 'icon' => 'bi-chat-square-quote', 'label' => 'Review Replies'],
    ['section' => 'Grow'],
    ['key' => 'offers', 'url' => 'owner/offers', 'icon' => 'bi-tag', 'label' => 'Offers'],
    ['key' => 'subscription', 'url' => 'owner/subscription', 'icon' => 'bi-star', 'label' => 'Premium'],
    ['key' => 'bulk', 'url' => 'owner/bulk-upload', 'icon' => 'bi-cloud-upload', 'label' => 'Bulk Upload'],
    ['section' => 'Account'],
    ['key' => 'account', 'url' => 'account', 'icon' => 'bi-person', 'label' => 'Account'],
    ['key' => 'website', 'url' => '', 'icon' => 'bi-globe', 'label' => 'View Website', 'external' => false],
];
?>
<aside class="op-sidebar" id="opSidebar">
    <div class="op-sidebar-brand">
        <a href="<?= url('owner/property-os') ?>">
            <img class="tis-brand-logo" src="<?= asset('images/logo-tripinstays.png') ?>" alt="<?= e(site_name()) ?>" width="200" height="54" decoding="async">
        </a>
    </div>
    <nav class="op-nav">
        <?php foreach ($navItems as $item): ?>
        <?php if (!empty($item['section'])): ?>
        <div class="op-nav-section"><?= e($item['section']) ?></div>
        <?php else: ?>
        <a href="<?= url($item['url']) ?>"
           class="op-nav-link<?= owner_nav_active($item['key']) ? ' is-active' : '' ?>">
            <i class="bi <?= e($item['icon']) ?>"></i>
            <?= e($item['label']) ?>
        </a>
        <?php endif; ?>
        <?php endforeach; ?>
    </nav>
    <div class="op-sidebar-foot">
        <a href="#" id="tisGuideLink" class="op-nav-link">
            <i class="bi bi-question-circle"></i> How to use
        </a>
        <script src="<?= url('ownerapi/guide.js') ?>" defer></script>
        <a href="<?= url('logout') ?>" class="op-nav-link">
            <i class="bi bi-box-arrow-right"></i> Logout
        </a>
    </div>
</aside>
<div class="op-sidebar-backdrop" id="opSidebarBackdrop"></div>
