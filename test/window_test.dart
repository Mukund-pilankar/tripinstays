import 'package:flutter_test/flutter_test.dart';
import 'package:tripinstays_owner/features/whatsapp/domain/whatsapp.dart';

void main() {
  test('24-hour window', () {
    final now = DateTime(2026, 12, 9, 12);
    Conversation c(Duration ago) => Conversation(id: 'c', numberId: 'n', guestName: 'g', guestPhone: 'p',
        messages: [WaMessage(id: 'm', text: 'hi', outgoing: false, at: now.subtract(ago))]);
    expect(c(const Duration(hours: 23)).windowOpen(now), isTrue);
    expect(c(const Duration(hours: 25)).windowOpen(now), isFalse);
  });
}
