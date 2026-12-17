/* TripInStays owner panel: first-run guide (Next / Skip). Replay from the sidebar "How to use". */
(function () {
  var steps = [
    ['bi-emoji-smile', 'Welcome to your owner panel', 'Manage enquiries, WhatsApp chats, bookings and money in one place. TripInStays never takes a booking fee or commission.'],
    ['bi-buildings', 'Add your properties', 'Open <b>Properties</b> to add each listing with photos, amenities, rules and price. You can also do this from the TripInStays Owner app. New listings go live after a quick approval.'],
    ['bi-whatsapp', 'Connect your WhatsApp Business', 'Open <b>Messages</b> and click <b>Connect WhatsApp Business</b>. Keep using the WhatsApp Business app on your phone; chats also show here and in the TripInStays Owner app.'],
    ['bi-person-plus', 'Every chat becomes a lead', 'A new guest who messages you is saved as a lead automatically and also appears in <b>Enquiries</b>. For older chats, click <b>Save as lead</b>.'],
    ['bi-alarm', 'Never miss a follow-up', 'Inside a chat, set the lead status, notes and a follow-up date with an optional automatic WhatsApp message. Due follow-ups show at the top of Messages.'],
    ['bi-calendar-check', 'Record bookings and payments', 'In <b>Bookings</b>, record each confirmed stay and every advance or balance you receive. Guests pay you directly; we only keep the record.'],
    ['bi-calendar2-range', 'Sync your OTA calendars', 'In <b>Calendar Sync</b>, paste your Airbnb, Booking.com or MakeMyTrip calendar link so those dates are blocked.'],
    ['bi-wallet2', 'Know your profit', 'In <b>Money</b>, add expenses like cleaning, staff and electricity to see what you collected, spent and earned each month.'],
  ];
  var KEY = 'tis_owner_guide_v1', i = 0, root;
  function css() {
    var s = document.createElement('style');
    s.textContent = '.tisg{position:fixed;inset:0;background:rgba(0,45,98,.45);z-index:3000;display:flex;align-items:center;justify-content:center;padding:16px}'
      + '.tisg-card{background:#fff;border-radius:18px;max-width:440px;width:100%;padding:28px 26px 20px;text-align:center;box-shadow:0 12px 32px rgba(0,45,98,.2);font-family:Lato,sans-serif;color:#002D62}'
      + '.tisg-ic{width:84px;height:84px;border-radius:50%;background:#DCE8F4;display:flex;align-items:center;justify-content:center;margin:0 auto 18px;font-size:38px}'
      + '.tisg h3{font-family:Roboto,sans-serif;font-weight:700;font-size:1.35rem;margin:0 0 10px}.tisg p{color:#5A6573;line-height:1.55;margin:0 0 18px}'
      + '.tisg-dots{display:flex;gap:6px;justify-content:center;margin-bottom:18px}.tisg-dots i{width:8px;height:8px;border-radius:4px;background:#D5E0EC;transition:width .2s}.tisg-dots i.on{width:22px;background:#002D62}'
      + '.tisg-row{display:flex;justify-content:space-between;align-items:center}.tisg button{border:0;border-radius:999px;padding:9px 22px;font-weight:700;cursor:pointer}'
      + '.tisg .pri{background:#002D62;color:#fff}.tisg .ghost{background:none;color:#3D9A1F}';
    document.head.appendChild(s);
  }
  function draw() {
    var s = steps[i], last = i === steps.length - 1;
    root.innerHTML = '<div class="tisg-card" role="dialog" aria-modal="true"><div class="tisg-ic"><i class="bi ' + s[0] + '"></i></div><h3>' + s[1] + '</h3><p>' + s[2] + '</p>'
      + '<div class="tisg-dots">' + steps.map(function (_, k) { return '<i class="' + (k === i ? 'on' : '') + '"></i>'; }).join('') + '</div>'
      + '<div class="tisg-row"><button class="ghost" data-a="skip" style="visibility:' + (last ? 'hidden' : 'visible') + '">Skip</button>'
      + '<span>' + (i > 0 ? '<button class="ghost" data-a="back">Back</button>' : '') + '<button class="pri" data-a="next">' + (last ? 'Get started' : 'Next') + '</button></span></div></div>';
  }
  function close() { localStorage.setItem(KEY, '1'); root.remove(); root = null; }
  window.tisGuide = function () {
    if (root) return;
    i = 0; root = document.createElement('div'); root.className = 'tisg';
    root.onclick = function (e) {
      var a = e.target.getAttribute('data-a');
      if (a === 'skip') close();
      else if (a === 'back') { i--; draw(); }
      else if (a === 'next') { if (i === steps.length - 1) close(); else { i++; draw(); } }
    };
    document.body.appendChild(root); draw();
  };
  css();
  document.addEventListener('DOMContentLoaded', function () {
    var link = document.getElementById('tisGuideLink');
    if (link) link.onclick = function (e) { e.preventDefault(); window.tisGuide(); };
    if (!localStorage.getItem(KEY)) window.tisGuide();
  });
})();
