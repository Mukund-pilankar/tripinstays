import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../app/theme.dart';

/// Two-way calendar sync with OTAs (Airbnb, Booking.com, MakeMyTrip, Agoda) through iCal links,
/// so a direct booking blocks the OTA calendar and an OTA booking blocks yours. No bookings are taken here.
class IcalFeed {
  final String id, propertyId, name, url;
  final DateTime? lastSync;
  final int blockedRanges;
  final String? error;
  const IcalFeed({required this.id, required this.propertyId, required this.name, required this.url, this.lastSync, this.blockedRanges = 0, this.error});
}

/// Accepts only https iCal links.
String? validateIcalUrl(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null || u.scheme != 'https' || u.host.isEmpty) return 'Paste the https iCal link from the OTA extranet';
  return null;
}

String exportUrl(String propertyToken) => 'https://tripinstays.com/ical/$propertyToken.ics';

class CalSyncNotifier extends StateNotifier<List<IcalFeed>> {
  CalSyncNotifier()
      : super([
          IcalFeed(id: 'f1', propertyId: 'p1', name: 'Airbnb', url: 'https://www.airbnb.co.in/calendar/ical/123.ics', lastSync: DateTime.now().subtract(const Duration(minutes: 12)), blockedRanges: 3),
          const IcalFeed(id: 'f2', propertyId: 'p1', name: 'Booking.com', url: 'https://admin.booking.com/hotel/ical/456.ics', error: 'Link returned 404, copy it again'),
        ]);
  void add(String name, String url) => state = [...state, IcalFeed(id: 'f${state.length + 1}', propertyId: 'p1', name: name, url: url.trim())];
  void remove(String id) => state = state.where((f) => f.id != id).toList();
}

final calSyncProvider = StateNotifierProvider<CalSyncNotifier, List<IcalFeed>>((_) => CalSyncNotifier());

class CalendarSyncScreen extends ConsumerWidget {
  const CalendarSyncScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feeds = ref.watch(calSyncProvider);
    final link = exportUrl('pt1');
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Calendar sync')),
      floatingActionButton: FloatingActionButton.extended(icon: const Icon(Icons.add_link), label: const Text('Add OTA calendar'), onPressed: () => _add(context, ref)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        BrandCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your TripInStays calendar link', style: t.titleMedium),
            const SizedBox(height: 6),
            Text('Paste this into Airbnb, Booking.com or MakeMyTrip so your direct bookings block those calendars.', style: t.bodySmall),
            const SizedBox(height: 10),
            SelectableText(link),
            const SizedBox(height: 10),
            OutlinedButton.icon(icon: const Icon(Icons.copy), label: const Text('Copy link'), onPressed: () {
              Clipboard.setData(ClipboardData(text: link));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Calendar link copied')));
            }),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(4, 16, 4, 6), child: Text('Imported OTA calendars (synced every 15 min)', style: t.titleMedium)),
        for (final f in feeds)
          BrandCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(f.error == null ? Icons.sync : Icons.sync_problem, color: f.error == null ? Brand.green : Colors.red),
              title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(f.error ?? (f.lastSync == null ? 'Waiting for first sync' : 'Synced ${DateFormat('d MMM, h:mm a').format(f.lastSync!)} · ${f.blockedRanges} blocked stays')),
              trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => ref.read(calSyncProvider.notifier).remove(f.id)),
            ),
          ),
      ]),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController(), url = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Add OTA calendar'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name, e.g. Airbnb')),
            const SizedBox(height: 10),
            TextField(controller: url, decoration: InputDecoration(labelText: 'iCal link', errorText: err)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final e = validateIcalUrl(url.text);
                if (e != null) return set(() => err = e);
                ref.read(calSyncProvider.notifier).add(name.text.isEmpty ? 'OTA' : name.text, url.text);
                Navigator.pop(c);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }
}
