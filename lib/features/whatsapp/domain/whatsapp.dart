/// A WhatsApp Business number connected through Meta Embedded Signup.
/// Coexistence: the owner keeps using the WhatsApp Business app on the same number.
class WaNumber {
  final String id, displayPhone, label, wabaId, quality;
  final bool coexistence;
  const WaNumber({required this.id, required this.displayPhone, required this.label, required this.wabaId,
      this.coexistence = true, this.quality = 'GREEN'});
}

class WaMessage {
  final String id, text, status; // sent, delivered, read, failed
  final bool outgoing;
  final DateTime at;
  const WaMessage({required this.id, required this.text, required this.outgoing, required this.at, this.status = 'sent'});
}

class Conversation {
  final String id, numberId, guestName, guestPhone;
  final String? assignedTo; // staff member in the team inbox
  final List<WaMessage> messages;
  const Conversation({required this.id, required this.numberId, required this.guestName, required this.guestPhone,
      this.assignedTo, this.messages = const []});

  DateTime? get lastInbound {
    DateTime? last;
    for (final m in messages.where((m) => !m.outgoing)) {
      if (last == null || m.at.isAfter(last)) last = m.at;
    }
    return last;
  }

  /// Free-form replies are allowed only within 24h of the guest's last message; otherwise templates only.
  bool windowOpen(DateTime now) => lastInbound != null && now.difference(lastInbound!) < const Duration(hours: 24);

  Conversation withMessage(WaMessage m) => Conversation(id: id, numberId: numberId, guestName: guestName,
      guestPhone: guestPhone, assignedTo: assignedTo, messages: [...messages, m]);
}

const minNumbersPerOwner = 2, maxNumbersPerOwner = 5;
