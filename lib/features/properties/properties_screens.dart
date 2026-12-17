import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/theme.dart';
import '../../core/api/http_api.dart';
import '../../core/widgets/async_list.dart';

/// Owner's listings on tripinstays.com: list, add, edit, photos and video link.
/// Uses the same tables and rules as the web owner panel (new listings go to admin approval).
final myPropertiesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>(
    (_) async => [for (final p in await Http.call('GET', '/properties') as List) Map<String, dynamic>.from(p)]);
final propertyFormProvider = FutureProvider.autoDispose<Map<String, dynamic>>((_) async => Map<String, dynamic>.from(await Http.call('GET', '/property-form')));
final propertyDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((_, id) async => Map<String, dynamic>.from(await Http.call('GET', '/properties/$id')));

Color _statusColor(String s) => switch (s) { 'approved' => Brand.green, 'pending' => Colors.orange, 'rejected' => Colors.red, _ => Brand.muted };
String _statusLabel(String s) => switch (s) { 'approved' => 'Live', 'pending' => 'Waiting for approval', 'rejected' => 'Needs changes', 'inactive' => 'Not public', _ => humanize(s) };

class MyPropertiesScreen extends ConsumerWidget {
  const MyPropertiesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncScreen<List<Map<String, dynamic>>>(
        title: 'My properties',
        provider: myPropertiesProvider,
        fab: FloatingActionButton.extended(onPressed: () => context.push('/properties/new'), icon: const Icon(Icons.add_home), label: const Text('Add property')),
        builder: (context, ref, ps) => RefreshIndicator(
          onRefresh: () => ref.refresh(myPropertiesProvider.future),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 96), children: [
            for (final p in ps)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: BrandCard(
                  padding: EdgeInsets.zero,
                  onTap: () => context.push('/properties/${p['id']}'),
                  child: Row(children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(Brand.radius)),
                      child: SizedBox(
                        width: 104, height: 96,
                        child: p['thumb'] == null ? Container(color: Brand.tint, child: const Icon(Icons.villa, color: Brand.navy, size: 36)) : Image.network('${p['thumb']}', fit: BoxFit.cover),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${p['name']}', style: Theme.of(context).textTheme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Text('₹${p['price_per_night'] ?? '—'} / night · ${p['bedrooms']} BR · ${p['max_guests']} guests', style: Theme.of(context).textTheme.bodySmall),
                          const SizedBox(height: 6),
                          Text(_statusLabel('${p['status']}'), style: TextStyle(color: _statusColor('${p['status']}'), fontWeight: FontWeight.w700, fontSize: 12)),
                        ]),
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                    const SizedBox(width: 8),
                  ]),
                ),
              ),
          ]),
        ),
      );
}

/// Add (id == 'new') or edit a property.
class PropertyFormScreen extends ConsumerStatefulWidget {
  final String id;
  const PropertyFormScreen({super.key, required this.id});
  @override
  ConsumerState<PropertyFormScreen> createState() => _F();
}

class _F extends ConsumerState<PropertyFormScreen> {
  final c = <String, TextEditingController>{};
  int? type, city;
  final amen = <int>{};
  bool pool = false, pets = false, luxury = false, loaded = false, saving = false;
  List<Map<String, dynamic>> images = [];
  String status = '';
  bool get isNew => widget.id == 'new';
  static const textFields = {
    'title': 'Property name *', 'price_per_night': 'Price per night (₹)', 'bedrooms': 'Bedrooms', 'bathrooms': 'Bathrooms', 'max_guests': 'Max guests',
    'short_description': 'Short description', 'description': 'Full description', 'address': 'Address', 'latitude': 'Latitude', 'longitude': 'Longitude',
    'check_in_time': 'Check-in time', 'check_out_time': 'Check-out time', 'house_rules': 'House rules', 'refund_policy': 'Cancellation and refund policy',
    'location_guide': 'How to reach', 'video_url': 'Video tour link (YouTube)',
  };
  static const numeric = {'price_per_night', 'bedrooms', 'bathrooms', 'max_guests', 'latitude', 'longitude'};
  static const multiline = {'description', 'house_rules', 'refund_policy', 'location_guide', 'address'};

  TextEditingController t(String k) => c.putIfAbsent(k, TextEditingController.new);

  void fill(Map<String, dynamic> p) {
    if (loaded) return;
    loaded = true;
    for (final k in textFields.keys) {
      final v = p[k];
      t(k).text = v == null ? '' : (k == 'price_per_night' ? '${(num.tryParse('$v') ?? 0).round()}' : '$v');
    }
    type = int.tryParse('${p['property_type_id']}');
    city = int.tryParse('${p['city_id']}');
    pool = '${p['has_pool']}' == '1';
    pets = '${p['is_pet_friendly']}' == '1';
    luxury = '${p['is_luxury']}' == '1';
    amen..clear()..addAll([for (final a in (p['amenity_ids'] ?? const []) as List) num0(a)]);
    images = [for (final i in (p['images'] ?? const []) as List) Map<String, dynamic>.from(i)];
    status = '${p['status'] ?? ''}';
  }

  Future<void> save() async {
    final m = ScaffoldMessenger.of(context);
    if (t('title').text.trim().isEmpty || type == null || city == null) {
      m.showSnackBar(const SnackBar(content: Text('Add a name, property type and city')));
      return;
    }
    setState(() => saving = true);
    final body = <String, Object?>{
      for (final k in textFields.keys) k: numeric.contains(k) ? num.tryParse(t(k).text.trim()) : t(k).text.trim(),
      'property_type_id': type, 'city_id': city, 'has_pool': pool, 'is_pet_friendly': pets, 'is_luxury': luxury, 'amenity_ids': amen.toList(),
    };
    try {
      final r = await Http.call(isNew ? 'POST' : 'PATCH', isNew ? '/properties' : '/properties/${widget.id}', body);
      ref.invalidate(myPropertiesProvider);
      if (!mounted) return;
      if (isNew) {
        m.showSnackBar(const SnackBar(content: Text('Saved. Now add photos. New listings go live after TripInStays approval.')));
        context.pushReplacement('/properties/${r['id']}');
      } else {
        ref.invalidate(propertyDetailProvider(widget.id));
        m.showSnackBar(const SnackBar(content: Text('Saved')));
      }
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> addPhotos() async {
    final m = ScaffoldMessenger.of(context);
    final picked = await ImagePicker().pickMultiImage(imageQuality: 85, maxWidth: 2400);
    if (picked.isEmpty) return;
    setState(() => saving = true);
    try {
      final files = [for (final x in picked) (x.name, await x.readAsBytes())];
      final r = await Http.upload('/properties/${widget.id}/images', 'images[]', files);
      setState(() => images = [for (final i in (r['images'] ?? const []) as List) Map<String, dynamic>.from(i)]);
      ref.invalidate(myPropertiesProvider);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> photoAction(Map<String, dynamic> img, bool delete) async {
    final r = await Http.call(delete ? 'DELETE' : 'POST', '/properties/${widget.id}/images/${img['id']}${delete ? '' : '/primary'}');
    setState(() => images = [for (final i in (r['images'] ?? const []) as List) Map<String, dynamic>.from(i)]);
    ref.invalidate(myPropertiesProvider);
  }

  Widget field(String k) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: t(k),
          keyboardType: numeric.contains(k) ? const TextInputType.numberWithOptions(decimal: true) : (multiline.contains(k) ? TextInputType.multiline : TextInputType.text),
          maxLines: multiline.contains(k) ? 4 : 1,
          minLines: 1,
          decoration: InputDecoration(labelText: textFields[k]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(propertyFormProvider);
    final detail = isNew ? null : ref.watch(propertyDetailProvider(widget.id));
    if (form.isLoading || (detail?.isLoading ?? false)) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    if (form.hasError || (detail?.hasError ?? false)) {
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.cloud_off, title: 'Could not load', body: '${form.error ?? detail?.error}'));
    }
    final f = form.value!;
    if (detail?.value != null) fill(detail!.value!);
    final th = Theme.of(context);
    Widget section(String s) => Padding(padding: const EdgeInsets.fromLTRB(0, 18, 0, 10), child: Text(s, style: th.textTheme.titleMedium));
    return Scaffold(
      appBar: AppBar(title: Text(isNew ? 'Add property' : 'Edit property')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving…' : (isNew ? 'Save and add photos' : 'Save changes'))),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        if (status.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: _statusColor(status).withValues(alpha: .1), borderRadius: BorderRadius.circular(12)),
            child: Text('Status: ${_statusLabel(status)}', style: TextStyle(color: _statusColor(status), fontWeight: FontWeight.w700)),
          ),
        if (!isNew) ...[
          section('Photos'),
          SizedBox(
            height: 110,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              InkWell(
                onTap: saving ? null : addPhotos,
                child: Container(width: 110, decoration: BoxDecoration(color: Brand.tint, borderRadius: BorderRadius.circular(14)),
                    child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_a_photo, color: Brand.navy), SizedBox(height: 6), Text('Add photos')])),
              ),
              for (final i in images)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Stack(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network('${i['thumb']}', width: 110, height: 110, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(width: 110, height: 110, color: Brand.tint, child: const Icon(Icons.image)))),
                    if ('${i['is_primary']}' == '1')
                      Positioned(left: 6, top: 6, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Brand.navy, borderRadius: BorderRadius.circular(8)),
                          child: const Text('Cover', style: TextStyle(color: Colors.white, fontSize: 11)))),
                    Positioned(
                      right: 0, top: 0,
                      child: PopupMenuButton<bool>(
                        icon: const CircleAvatar(radius: 13, backgroundColor: Colors.white, child: Icon(Icons.more_vert, size: 16)),
                        onSelected: (del) => photoAction(i, del),
                        itemBuilder: (_) => const [PopupMenuItem(value: false, child: Text('Make cover photo')), PopupMenuItem(value: true, child: Text('Delete'))],
                      ),
                    ),
                  ]),
                ),
            ]),
          ),
        ],
        section('Basics'),
        field('title'),
        DropdownButtonFormField<int>(
          value: type, decoration: const InputDecoration(labelText: 'Property type *'),
          items: [for (final x in f['types'] as List) DropdownMenuItem(value: num0(x['id']), child: Text('${x['name']}'))],
          onChanged: (v) => setState(() => type = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: city, isExpanded: true, decoration: const InputDecoration(labelText: 'City *'),
          items: [for (final x in f['cities'] as List) DropdownMenuItem(value: num0(x['id']), child: Text('${x['name']}'))],
          onChanged: (v) => setState(() => city = v),
        ),
        const SizedBox(height: 12),
        for (final k in ['price_per_night', 'bedrooms', 'bathrooms', 'max_guests']) field(k),
        section('Describe your place'),
        for (final k in ['short_description', 'description']) field(k),
        SwitchListTile(value: pool, onChanged: (v) => setState(() => pool = v), title: const Text('Swimming pool')),
        SwitchListTile(value: pets, onChanged: (v) => setState(() => pets = v), title: const Text('Pet friendly')),
        SwitchListTile(value: luxury, onChanged: (v) => setState(() => luxury = v), title: const Text('Luxury stay')),
        section('Amenities'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in f['amenities'] as List)
            FilterChip(label: Text('${a['name']}'), selected: amen.contains(num0(a['id'])),
                onSelected: (on) => setState(() => on ? amen.add(num0(a['id'])) : amen.remove(num0(a['id'])))),
        ]),
        section('Location'),
        for (final k in ['address', 'latitude', 'longitude', 'location_guide']) field(k),
        section('Rules and timings'),
        for (final k in ['check_in_time', 'check_out_time', 'house_rules', 'refund_policy']) field(k),
        section('Video tour'),
        if (f['canAddVideo'] == true) field('video_url') else const Text('Video tours are part of TripInStays Premium. Get Premium from More > Plans and add-ons.'),
      ]),
    );
  }
}
