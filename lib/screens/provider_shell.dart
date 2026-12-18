import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../calendar.dart';
import '../account.dart';
import '../gallery.dart';
import '../helpers.dart';
import '../ratings_section.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'notifications.dart';

class ProviderShell extends ConsumerWidget {
  const ProviderShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(providerTabProvider);
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: tab, children: const [ProviderHomeTab(), ProviderReservationsTab(), ProviderProfileTab()]),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: C.blush,
        selectedIndex: tab,
        onDestinationSelected: (i) => ref.read(providerTabProvider.notifier).set(i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.assignment_outlined), selectedIcon: Icon(Icons.assignment), label: 'Reservations'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class RequestCard extends ConsumerWidget {
  const RequestCard({super.key, required this.booking});
  final Booking booking;

  Future<void> _set(BuildContext context, BookingsNotifier n, String id, BookingStatus s) async {
    final err = await n.setStatus(id, s);
    if (err != null && context.mounted) toast(context, err);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = booking;
    final notifier = ref.read(bookingsProvider.notifier);
    Widget actions;
    if (b.status == BookingStatus.pending) {
      actions = Row(children: [
        Expanded(child: PrimaryButton(label: 'Accept', compact: true, onPressed: () => _set(context, notifier, b.id, BookingStatus.confirmed))),
        const SizedBox(width: 8),
        Expanded(child: PrimaryButton(label: 'Reject', compact: true, color: C.blush, fg: C.plum, onPressed: () => _set(context, notifier, b.id, BookingStatus.rejected))),
      ]);
    } else if (b.status == BookingStatus.confirmed) {
      actions = PrimaryButton(label: 'Mark as finished', compact: true, onPressed: () => _set(context, notifier, b.id, BookingStatus.finished));
    } else {
      actions = Text(statusLabel(b.status), style: const TextStyle(color: C.grey, fontWeight: FontWeight.w600));
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Avatar(name: b.brideName, size: 72),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b.brideName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            Row(children: [
              const Icon(Icons.location_on_outlined, size: 14, color: C.mauve),
              Expanded(child: Text(b.brideAddress, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.mauve, fontSize: 13))),
            ]),
            Text('${fmtShort(b.date)} at ${b.time}', style: const TextStyle(color: C.plum, fontWeight: FontWeight.w700)),
            Text(b.package.name, style: const TextStyle(color: C.mauve, fontSize: 13)),
            if (b.status == BookingStatus.confirmed && b.bridePhone.isNotEmpty) ContactLine(phone: b.bridePhone),
            const SizedBox(height: 8),
            actions,
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Home

class ProviderHomeTab extends ConsumerWidget {
  const ProviderHomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(ownerProvider);
    final all = ref.watch(ownerBookingsProvider);
    final now = DateTime.now();
    final pending = all.where((b) => b.status == BookingStatus.pending).toList();
    final upcoming = all.where((b) => b.status == BookingStatus.confirmed && !b.date.isBefore(DateTime(now.year, now.month, now.day))).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final thisMonth = all.where((b) => (b.status == BookingStatus.confirmed || b.status == BookingStatus.finished) && b.date.year == now.year && b.date.month == now.month).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: C.blush, borderRadius: BorderRadius.circular(40)),
          child: Row(children: [
            Avatar(name: owner.name, path: owner.avatarPath, size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(owner.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text(owner.service.label, style: const TextStyle(color: C.mauve, fontSize: 13)),
              ]),
            ),
            CircleAvatar(
              backgroundColor: Colors.white,
              child: IconButton(
                icon: const Icon(Icons.notifications_none, color: C.navy),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen(role: Role.provider))),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _stat('$thisMonth', 'booked this month')),
          const SizedBox(width: 12),
          Expanded(child: _stat('${pending.length}', 'new requests')),
        ]),
        const SizedBox(height: 18),
        const Text('Next reservation', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 8),
        if (upcoming.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: const Text('No upcoming reservations.', style: TextStyle(color: C.mauve)),
          )
        else
          _next(upcoming.first),
        const SizedBox(height: 16),
        const Text('My calendar', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 4),
        const Text('Accepted bookings lock their day. Tap a free day to close it, tap again to reopen.',
            style: TextStyle(color: C.mauve, fontSize: 13)),
        const SizedBox(height: 8),
        Builder(builder: (context) {
          final booked = {
            ...owner.bookedDays,
            for (final b in all)
              if (b.status == BookingStatus.confirmed) dayKey(b.date),
          };
          return AvailabilityCalendar(
            booked: booked,
            off: owner.offDays,
            onTapDay: (d) async {
              final k = dayKey(d);
              if (booked.contains(k)) {
                final b = all.where((x) => x.status == BookingStatus.confirmed && dayKey(x.date) == k).firstOrNull;
                toast(context, b == null ? 'This day is booked.' : 'Booked: ${b.brideName} at ${b.time}.');
                return;
              }
              final off = !owner.offDays.contains(k);
              if (off && pending.any((b) => dayKey(b.date) == k)) {
                toast(context, 'You have a request on this day. Accept or reject it first.');
                return;
              }
              final err = await ref.read(providersProvider.notifier).setDayOff(owner.id, d, off);
              if (!context.mounted) return;
              toast(context, err ?? (off ? '${fmtShort(d)} is closed.' : '${fmtShort(d)} is open again.'));
            },
          );
        }),
        const SizedBox(height: 16),
        const Text('Recent new requests', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 8),
        if (pending.isEmpty) const Text('No new requests right now.', style: TextStyle(color: C.mauve)),
        for (final b in pending.take(2)) RequestCard(booking: b),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: C.blush, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Switch(
                value: owner.available,
                activeColor: C.plum,
                onChanged: (v) => ref.read(providersProvider.notifier).update(ref.read(ownerIdProvider), (o) => o.copyWith(available: v)),
              ),
              const SizedBox(width: 6),
              const Expanded(child: Text('Available for new requests', style: TextStyle(fontWeight: FontWeight.w600))),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Text(
                owner.available ? 'Brides can find you in search and send requests.' : 'You’re hidden from search until you turn this back on.',
                style: const TextStyle(color: C.mauve, fontSize: 13),
              ),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _stat(String n, String label) => Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(color: C.plum, borderRadius: BorderRadius.circular(24)),
        child: Column(children: [
          Text(n, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ]),
      );

  Widget _next(Booking b) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Avatar(name: b.brideName, size: 64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Booking with ${b.brideName}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('${fmtDate(b.date)} · ${b.time}', style: const TextStyle(color: C.mauve, fontSize: 13)),
              Text(b.package.name, style: const TextStyle(color: C.mauve, fontSize: 13)),
              if (b.bridePhone.isNotEmpty) ContactLine(phone: b.bridePhone),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: C.grey, borderRadius: BorderRadius.circular(8)),
                child: const Text('Confirmed', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ]),
      );
}

// -------------------------------------------------------- Reservations

class ProviderReservationsTab extends ConsumerStatefulWidget {
  const ProviderReservationsTab({super.key});
  @override
  ConsumerState<ProviderReservationsTab> createState() => _ResState();
}

class _ResState extends ConsumerState<ProviderReservationsTab> {
  BookingStatus _filter = BookingStatus.pending;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(ownerBookingsProvider);
    final list = all.where((b) => b.status == _filter).toList()..sort((a, b) => a.date.compareTo(b.date));
    const chips = [
      ('New', BookingStatus.pending),
      ('Accepted', BookingStatus.confirmed),
      ('Rejected', BookingStatus.rejected),
      ('Finished', BookingStatus.finished),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Reservations:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
        const SizedBox(height: 10),
        Row(children: [
          for (final c in chips)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _filter = c.$2),
                child: Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _filter == c.$2 ? C.mauve : C.plum, borderRadius: BorderRadius.circular(20)),
                  child: Text(c.$1, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nothing here yet.', style: TextStyle(color: C.mauve)))),
        for (final b in list) RequestCard(booking: b),
      ],
    );
  }
}

// ------------------------------------------------------------- Profile

class ProviderProfileTab extends ConsumerStatefulWidget {
  const ProviderProfileTab({super.key});
  @override
  ConsumerState<ProviderProfileTab> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<ProviderProfileTab> {
  final _nameC = TextEditingController();
  bool _editName = false;
  int? _editPkg; // index being edited, -1 for a new package

  @override
  void dispose() {
    _nameC.dispose();
    super.dispose();
  }

  void _update(ProviderInfo Function(ProviderInfo) f) => ref.read(providersProvider.notifier).update(ref.read(ownerIdProvider), f);

  Future<void> _saveWith(ProviderInfo Function(ProviderInfo) f, String done) async {
    final err = await ref.read(providersProvider.notifier).save(ref.read(ownerIdProvider), f);
    if (mounted) toast(context, err ?? done);
  }

  Future<void> _pickAvatar() async {
    final img = await pickImageData(maxWidth: 320);
    if (img != null) await _saveWith((o) => o.copyWith(avatarPath: img), 'Profile photo saved');
  }

  Future<void> _addWork() async {
    if (ref.read(ownerProvider).works.length >= maxWorks) {
      toast(context, 'You can keep up to $maxWorks photos. Delete one first.');
      return;
    }
    final x = await pickImageData();
    if (x == null) return;
    await _saveWith((o) => o.copyWith(works: [...o.works, x]), 'Photo added');
  }

  Future<void> _deleteWork(int i) =>
      _saveWith((o) => o.copyWith(works: [...o.works]..removeAt(i)), 'Photo deleted');

  @override
  Widget build(BuildContext context) {
    final o = ref.watch(ownerProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        Center(child: GestureDetector(onTap: _pickAvatar, child: Avatar(name: o.name, path: o.avatarPath, size: 100, ring: true))),
        const SizedBox(height: 12),
        if (_editName)
          Row(children: [
            Expanded(
              child: TextField(
                controller: _nameC,
                autofocus: true,
                style: const TextStyle(fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  filled: true, fillColor: Colors.white,
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.plum)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.plum, width: 2)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              backgroundColor: C.plum,
              child: IconButton(
                icon: const Icon(Icons.check, color: Colors.white),
                onPressed: () {
                  final v = _nameC.text.trim();
                  if (v.isNotEmpty) _update((x) => x.copyWith(name: v));
                  setState(() => _editName = false);
                },
              ),
            ),
            const SizedBox(width: 6),
            CircleAvatar(
              backgroundColor: Colors.white,
              child: IconButton(icon: const Icon(Icons.close, color: C.plum), onPressed: () => setState(() => _editName = false)),
            ),
          ])
        else
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            InkWell(
              onTap: () {
                _nameC.text = o.name;
                setState(() => _editName = true);
              },
              child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.edit_outlined, size: 18, color: C.plum)),
            ),
            Text(o.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          ]),
        InkWell(
          onTap: () async {
            final v = await askText(context, 'Address', o.address);
            if (v != null && v.isNotEmpty) _update((x) => x.copyWith(address: v));
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.edit_outlined, size: 14, color: C.mauve),
              const SizedBox(width: 4),
              Text(o.address.isEmpty ? 'Add address' : o.address, style: const TextStyle(color: C.mauve, fontSize: 13)),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          for (final t in o.service.tags)
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(vertical: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: C.plum, borderRadius: BorderRadius.circular(20)),
                child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        const Text('Previous work:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 4),
        const Text('Tap a photo to open it. Tap + to add more.', style: TextStyle(color: C.mauve, fontSize: 13)),
        const SizedBox(height: 8),
        WorksGallery(works: o.works, onAdd: _addWork, onDelete: _deleteWork),
        const SizedBox(height: 16),
        RatingsSection(provider: o),
        const SizedBox(height: 16),
        const Text('Our profiles:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _social('f', 'Facebook', const Color(0xFF1877F2), o.facebook, (v) => _update((x) => x.copyWith(facebook: v)))),
          const SizedBox(width: 10),
          Expanded(child: _social('in', 'Instagram', const Color(0xFFC13584), o.instagram, (v) => _update((x) => x.copyWith(instagram: v)))),
        ]),
        const SizedBox(height: 16),
        const Text('Our packages:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 8),
        if (o.packages.isEmpty && _editPkg == null)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Add at least one package so brides can find and book you.', style: TextStyle(color: C.mauve, fontSize: 13)),
          ),
        for (var i = 0; i < o.packages.length; i++)
          _editPkg == i
              ? PackageForm(
                  service: o.service,
                  initial: o.packages[i],
                  onCancel: () => setState(() => _editPkg = null),
                  onOk: (p) {
                    final list = [...o.packages];
                    list[i] = p;
                    _update((x) => x.copyWith(packages: list));
                    setState(() => _editPkg = null);
                  },
                )
              : _tile(o, i),
        if (_editPkg == -1)
          PackageForm(
            service: o.service,
            onCancel: () => setState(() => _editPkg = null),
            onOk: (p) {
              _update((x) => x.copyWith(packages: [...o.packages, p]));
              setState(() => _editPkg = null);
            },
          ),
        if (_editPkg == null)
          TextButton.icon(
            onPressed: () => setState(() => _editPkg = -1),
            icon: const Icon(Icons.add, color: C.plum),
            label: const Text('Add package', style: TextStyle(color: C.plum, fontWeight: FontWeight.w700)),
          ),
        const SizedBox(height: 8),
        const AccountActions(),
      ],
    );
  }

  Widget _social(String mark, String label, Color markColor, String value, void Function(String) onSave) => InkWell(
        onTap: () async {
          final v = await askText(context, '$label link or handle', value);
          if (v != null) onSave(v);
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(color: const Color(0xFFCDAAB0), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            CircleAvatar(radius: 11, backgroundColor: Colors.white, child: Text(mark, style: const TextStyle(color: C.plum, fontWeight: FontWeight.w800, fontSize: 11))),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
            Icon(value.isEmpty ? Icons.add : Icons.check, color: Colors.white, size: 16),
          ]),
        ),
      );

  Widget _tile(ProviderInfo o, int i) {
    final p = o.packages[i];
    final selected = o.featured == i;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        InkWell(
          onTap: () => _update((x) => x.copyWith(featured: i)),
          child: Padding(padding: const EdgeInsets.all(4), child: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: C.plum)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${p.summary(o.service)} · ${p.price} EGP', style: const TextStyle(color: C.mauve, fontSize: 13)),
          ]),
        ),
        IconButton(icon: const Icon(Icons.edit_outlined, size: 18, color: C.plum), onPressed: () => setState(() => _editPkg = i)),
      ]),
    );
  }
}

class PackageForm extends StatefulWidget {
  const PackageForm({super.key, required this.service, this.initial, required this.onCancel, required this.onOk});
  final ServiceType service;
  final ServicePackage? initial;
  final VoidCallback onCancel;
  final void Function(ServicePackage) onOk;
  @override
  State<PackageForm> createState() => _PackageFormState();
}

class _PackageFormState extends State<PackageForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _hours = TextEditingController(text: widget.initial == null ? '' : '${widget.initial!.hours}');
  late final _pics = TextEditingController(text: widget.initial == null ? '' : '${widget.initial!.pictures}');
  late final _price = TextEditingController(text: widget.initial == null ? '' : '${widget.initial!.price}');
  late bool _album = widget.initial?.album ?? false;

  bool get _photo => widget.service == ServiceType.photographer;

  @override
  void dispose() {
    for (final c in [_name, _hours, _pics, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: C.plum)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: C.plum)),
      );

  Widget _num(String label, TextEditingController c) => TextField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: _dec(label),
      );

  void _ok() {
    final hours = int.tryParse(_hours.text) ?? 0;
    final price = int.tryParse(_price.text) ?? 0;
    final pics = _photo ? (int.tryParse(_pics.text) ?? 0) : 0;
    if (_name.text.trim().isEmpty || hours <= 0 || price <= 0 || (_photo && pics <= 0)) {
      toast(context, 'Please fill in every field with valid numbers.');
      return;
    }
    widget.onOk(ServicePackage(id: widget.initial?.id ?? '', name: _name.text.trim(), hours: hours, pictures: pics, album: _photo && _album, price: price));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.plum)),
      child: Column(children: [
        TextField(controller: _name, decoration: _dec('Package name')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _num('Hours', _hours)),
          if (_photo) ...[
            const SizedBox(width: 8),
            Expanded(child: _num('Pictures', _pics)),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<bool>(
                value: _album,
                decoration: _dec('Album'),
                items: const [DropdownMenuItem(value: true, child: Text('Yes')), DropdownMenuItem(value: false, child: Text('No'))],
                onChanged: (v) => setState(() => _album = v ?? false),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 8),
        _num('Price (EGP)', _price),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: widget.onCancel,
              style: OutlinedButton.styleFrom(foregroundColor: C.plum, side: const BorderSide(color: C.plum), minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
              child: const Text('Cancel'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton(
              onPressed: _ok,
              style: ElevatedButton.styleFrom(backgroundColor: C.plum, foregroundColor: Colors.white, elevation: 0, minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
              child: const Text('OK', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ]),
    );
  }
}
