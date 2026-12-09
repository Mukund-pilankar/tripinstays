enum LeadSource { portal, whatsapp, walkIn, referral, other }
enum LeadStatus { fresh, contacted, followUp, confirmed, lost }

class Lead {
  final String id, name, phone, propertyId;
  final LeadSource source;
  final LeadStatus status;
  final DateTime createdAt;
  final int guests;
  const Lead({required this.id, required this.name, required this.phone, required this.propertyId,
      required this.source, required this.status, required this.createdAt, this.guests = 2});
  Lead copyWith({LeadStatus? status}) => Lead(id: id, name: name, phone: phone, propertyId: propertyId,
      source: source, status: status ?? this.status, createdAt: createdAt, guests: guests);
}
