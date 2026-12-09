enum TemplateStatus { approved, pending, rejected }
enum TemplateCategory { marketing, utility, authentication }

class WaTemplate {
  final String id, name, numberId, language, body;
  final TemplateStatus status;
  final TemplateCategory category;
  const WaTemplate({required this.id, required this.name, required this.numberId, required this.language,
      required this.body, required this.status, required this.category});

  /// Variables are {{1}}, {{2}} ... as Meta requires.
  int get variableCount => RegExp(r'\{\{\d+\}\}').allMatches(body).length;
  String preview(List<String> vars) {
    var out = body;
    for (var i = 0; i < vars.length; i++) {
      out = out.replaceAll('{{${i + 1}}}', vars[i]);
    }
    return out;
  }
}

const _stop = '\nReply STOP to opt out.';
const _stopHi = '\nबंद करने के लिए STOP लिखें।';

/// Starter library pre-submitted for every number (name, category, EN, HI).
const starterTemplates = <(String, TemplateCategory, String, String)>[
  ('lead_auto_reply', TemplateCategory.utility, 'Hi {{1}}, thanks for asking about {{2}}. We will reply shortly with availability and price.', 'नमस्ते {{1}}, {{2}} के बारे में पूछने के लिए धन्यवाद। हम जल्द ही उपलब्धता और कीमत बताएंगे।'),
  ('follow_up_1', TemplateCategory.utility, 'Hi {{1}}, just checking if you have any questions about {{2}}.', 'नमस्ते {{1}}, क्या {{2}} के बारे में कोई सवाल है?'),
  ('follow_up_2', TemplateCategory.utility, 'Hi {{1}}, your dates at {{2}} are still open. Shall we hold them?', 'नमस्ते {{1}}, {{2}} पर आपकी तारीखें अभी खाली हैं। क्या हम रोक दें?'),
  ('follow_up_3', TemplateCategory.utility, 'Hi {{1}}, last reminder about {{2}}. Reply anytime.', 'नमस्ते {{1}}, {{2}} के बारे में आखिरी याद। कभी भी जवाब दें।'),
  ('booking_confirmation', TemplateCategory.utility, 'Hi {{1}}, your stay at {{2}} from {{3}} is confirmed.', 'नमस्ते {{1}}, {{2}} पर {{3}} से आपका ठहराव पक्का है।'),
  ('payment_reminder', TemplateCategory.utility, 'Hi {{1}}, a balance of ₹{{2}} is due for your stay at {{3}}. Please pay the owner directly.', 'नमस्ते {{1}}, {{3}} के लिए ₹{{2}} बाकी है। कृपया सीधे मालिक को भुगतान करें।'),
  ('pre_arrival', TemplateCategory.utility, 'Hi {{1}}, see you on {{2}}! Location: {{3}}. Check-in from {{4}}.', 'नमस्ते {{1}}, {{2}} को मिलते हैं! लोकेशन: {{3}}। चेक-इन {{4}} से।'),
  ('checkout_thanks', TemplateCategory.utility, 'Thank you for staying at {{1}}, {{2}}!', '{{1}} में रुकने के लिए धन्यवाद, {{2}}!'),
  ('review_request', TemplateCategory.utility, 'Hi {{1}}, how was {{2}}? Share a quick review: {{3}}', 'नमस्ते {{1}}, {{2}} कैसा लगा? रिव्यू दें: {{3}}'),
  ('birthday', TemplateCategory.marketing, 'Happy birthday {{1}}! Enjoy {{2}}% off your next stay at {{3}}.$_stop', 'जन्मदिन मुबारक {{1}}! {{3}} पर अगली बुकिंग पर {{2}}% छूट।$_stopHi'),
  ('anniversary', TemplateCategory.marketing, 'Happy anniversary {{1}}! Celebrate with a getaway at {{2}}.$_stop', 'सालगिरह मुबारक {{1}}! {{2}} पर जश्न मनाएं।$_stopHi'),
  ('festival_offer', TemplateCategory.marketing, '{{1}} greetings! Special offer at {{2}}: {{3}}.$_stop', '{{1}} की शुभकामनाएं! {{2}} पर खास ऑफर: {{3}}।$_stopHi'),
  ('referral', TemplateCategory.marketing, 'Hi {{1}}, refer a friend to {{2}} and both get {{3}}. Link: {{4}}$_stop', 'नमस्ते {{1}}, दोस्त को {{2}} रेफर करें, दोनों को {{3}} मिलेगा। लिंक: {{4}}$_stopHi'),
];
