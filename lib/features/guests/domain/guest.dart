enum GuestSource { portal, whatsapp, walkIn, referral, other }

class Guest {
  final String id, name, phone; // phone in E.164, unique per owner
  final String? email, city, preferredPropertyId, language, notes;
  final DateTime? birthday, anniversary, lastStay, optInAt;
  final int familySize, lifetimeStays, lifetimeValueInr; // value is recorded, never collected by TripInStays
  final List<String> tags;
  final bool marketingOptIn;
  final String? optInSource;
  final GuestSource source;
  const Guest({required this.id, required this.name, required this.phone, this.email, this.city, this.preferredPropertyId,
      this.language = 'en', this.notes, this.birthday, this.anniversary, this.lastStay, this.optInAt, this.familySize = 2,
      this.lifetimeStays = 0, this.lifetimeValueInr = 0, this.tags = const [], this.marketingOptIn = false, this.optInSource,
      this.source = GuestSource.other});

  Guest copyWith({String? name, bool? marketingOptIn, DateTime? optInAt, String? optInSource, List<String>? tags,
          int? lifetimeStays, int? lifetimeValueInr, String? email, String? city}) =>
      Guest(id: id, name: name ?? this.name, phone: phone, email: email ?? this.email, city: city ?? this.city,
          preferredPropertyId: preferredPropertyId, language: language, notes: notes, birthday: birthday,
          anniversary: anniversary, lastStay: lastStay, optInAt: optInAt ?? this.optInAt, familySize: familySize,
          lifetimeStays: lifetimeStays ?? this.lifetimeStays, lifetimeValueInr: lifetimeValueInr ?? this.lifetimeValueInr,
          tags: tags ?? this.tags, marketingOptIn: marketingOptIn ?? this.marketingOptIn,
          optInSource: optInSource ?? this.optInSource, source: source);
}

/// Normalises Indian numbers to E.164 for matching.
String normalizePhone(String raw) {
  final d = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (d.startsWith('+')) return d;
  if (d.length == 10) return '+91$d';
  if (d.length == 12 && d.startsWith('91')) return '+$d';
  return d;
}

/// Merges [dup] into [keep]: sums stats, unions tags, keeps the earlier opt-in only if both consented.
Guest mergeGuestRecords(Guest keep, Guest dup) => keep.copyWith(
      email: keep.email ?? dup.email,
      city: keep.city ?? dup.city,
      tags: {...keep.tags, ...dup.tags}.toList(),
      lifetimeStays: keep.lifetimeStays + dup.lifetimeStays,
      lifetimeValueInr: keep.lifetimeValueInr + dup.lifetimeValueInr,
      marketingOptIn: keep.marketingOptIn && dup.marketingOptIn,
    );

/// DPDP: STOP / UNSUBSCRIBE replies turn off marketing opt-in.
bool isOptOutReply(String text) => RegExp(r'^\s*(stop|unsubscribe|band karo)\s*$', caseSensitive: false).hasMatch(text);
