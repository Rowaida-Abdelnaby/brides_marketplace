import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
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
import 'providers_map.dart';

class BrideShell extends ConsumerWidget {
  const BrideShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(tabProvider);
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: tab, children: const [HomeTab(), ChecklistTab(), SearchTab(), ProfileTab()]),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: C.blush,
        selectedIndex: tab,
        onDestinationSelected: (i) => ref.read(tabProvider.notifier).set(i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: 'Checklist'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

void _goBook(WidgetRef ref, ServiceType s) {
  ref.read(searchProvider.notifier).setService(s);
  ref.read(tabProvider.notifier).set(2);
}

// ---------------------------------------------------------------- Home

class HomeTab extends ConsumerStatefulWidget {
  const HomeTab({super.key});
  @override
  ConsumerState<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends ConsumerState<HomeTab> {
  ServiceType _choice = ServiceType.photographer;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider);
    final all = ref.watch(myBookingsProvider);
    final upcoming = all.where((b) => b.isActive).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final next = upcoming.isEmpty ? null : upcoming.first;
    final wd = user.weddingDate;
    final days = wd == null ? null : wd.difference(DateTime.now()).inDays.clamp(0, 99999).toInt();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: C.blush, borderRadius: BorderRadius.circular(40)),
          child: Row(children: [
            Avatar(name: user.name, path: user.avatarPath, size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Row(children: [
                  const Icon(Icons.location_on_outlined, size: 14, color: C.mauve),
                  Expanded(child: Text(user.address, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.mauve, fontSize: 12))),
                ]),
              ]),
            ),
            CircleAvatar(
              backgroundColor: Colors.white,
              child: IconButton(
                icon: const Icon(Icons.notifications_none, color: C.navy),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen(role: Role.bride))),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => pickWeddingDate(context, ref),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: C.plum, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Your wedding in', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(wd == null ? 'Tap to set your wedding date' : fmtDate(wd), style: const TextStyle(color: Colors.white70)),
                ]),
              ),
              if (days != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    Text('$days', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
                    const Text('days', style: TextStyle(color: Colors.white)),
                  ]),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 18),
        const Text('Next reservation', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 8),
        if (next == null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: const Text('No reservations yet. Book your first service below.', style: TextStyle(color: C.mauve)),
          )
        else
          BookingCard(booking: next),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Expanded(
              child: Column(children: [
                for (final s in ServiceType.values.reversed)
                  InkWell(
                    onTap: () => setState(() => _choice = s),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        Icon(_choice == s ? Icons.check_circle : Icons.radio_button_unchecked, color: C.mauve),
                        const SizedBox(width: 10),
                        Text(s.label, style: const TextStyle(fontWeight: FontWeight.w700, color: C.mauve)),
                      ]),
                    ),
                  ),
              ]),
            ),
            PrimaryButton(label: 'Book now', onPressed: () => _goBook(ref, _choice), compact: true),
          ]),
        ),
      ],
    );
  }
}

// ----------------------------------------------------------- Checklist

class ChecklistTab extends ConsumerWidget {
  const ChecklistTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(myBookingsProvider);
    final manual = ref.watch(manualProvider);
    final services = ServiceType.values.reversed.toList();
    final doneServices = services.where((s) => activeBookingFor(all, s)?.status == BookingStatus.confirmed).length;
    final total = services.length + manualItems.length;
    final pct = (doneServices + manual.length) / total;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Your checklist', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: C.plum, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('You finished ${(pct * 100).round()}% of your list', style: const TextStyle(color: Colors.white, fontSize: 16)),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: pct, minHeight: 6, backgroundColor: Colors.white24, color: Colors.white),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('Book on the app:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 8),
        for (final s in services) _row(context, ref, s, activeBookingFor(all, s)),
        const SizedBox(height: 8),
        const Text('Other things to do:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        const SizedBox(height: 8),
        for (final m in manualItems) _manualRow(ref, m, manual.contains(m)),
      ],
    );
  }

  Widget _manualRow(WidgetRef ref, String label, bool done) => GestureDetector(
        onTap: () => ref.read(manualProvider.notifier).toggle(label),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: C.mauve),
            const SizedBox(width: 12),
            Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: C.mauve, decoration: done ? TextDecoration.lineThrough : null)),
          ]),
        ),
      );

  Widget _row(BuildContext context, WidgetRef ref, ServiceType s, Booking? b) {
    final booked = b != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(booked ? Icons.check_circle : Icons.radio_button_unchecked, color: C.mauve),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.label, style: const TextStyle(fontWeight: FontWeight.w700, color: C.mauve)),
            if (b != null) Text('${b.provider.name} · ${fmtDate(b.date)}', style: const TextStyle(fontSize: 13, color: C.grey)),
            if (b != null && b.status == BookingStatus.confirmed && b.provider.phone.isNotEmpty) ContactLine(phone: b.provider.phone),
          ]),
        ),
        b != null
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(color: C.grey, borderRadius: BorderRadius.circular(8)),
                child: Text(b.status == BookingStatus.confirmed ? 'Confirmed' : 'Pending', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              )
            : PrimaryButton(label: 'Book now', onPressed: () => _goBook(ref, s), compact: true),
      ]),
    );
  }
}

// -------------------------------------------------------------- Search

class SearchTab extends ConsumerStatefulWidget {
  const SearchTab({super.key});
  @override
  ConsumerState<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends ConsumerState<SearchTab> {
  final _min = TextEditingController();
  final _max = TextEditingController();
  DateTime _focused = DateTime.now();

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _search() {
    final q = ref.read(searchProvider);
    ref.read(searchProvider.notifier).set(SearchQuery(
          service: q.service,
          date: q.date,
          city: q.city,
          minPrice: int.tryParse(_min.text),
          maxPrice: int.tryParse(_max.text),
        ));
    Navigator.push(context, MaterialPageRoute(builder: (_) => const ResultsScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(searchProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Center(child: Text('Find your service', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18))),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: C.plum, borderRadius: BorderRadius.circular(30)),
          child: Row(children: [
            for (final s in ServiceType.values)
              Expanded(
                child: GestureDetector(
                  onTap: () => ref.read(searchProvider.notifier).setService(s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: q.service == s ? const Color(0xFF45062C) : Colors.transparent, borderRadius: BorderRadius.circular(24)),
                    child: Text(s.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        const Center(child: Text('Choose your wedding day', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17))),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: TableCalendar(
            firstDay: DateTime(2020),
            lastDay: DateTime(2035),
            focusedDay: _focused,
            enabledDayPredicate: (d) => !d.isBefore(today),
            selectedDayPredicate: (d) => q.date != null && isSameDay(d, q.date),
            onDaySelected: (sel, foc) {
              setState(() => _focused = foc);
              ref.read(searchProvider.notifier).set(SearchQuery(service: q.service, date: sel, city: q.city, minPrice: q.minPrice, maxPrice: q.maxPrice));
            },
            onPageChanged: (f) => _focused = f,
            headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true),
            calendarStyle: const CalendarStyle(
              selectedDecoration: BoxDecoration(color: C.plum, shape: BoxShape.circle),
              todayDecoration: BoxDecoration(color: C.blush, shape: BoxShape.circle),
              todayTextStyle: TextStyle(color: C.navy),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: C.blush, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            DropdownButtonFormField<String?>(
              value: q.city,
              hint: const Text('Add location'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Any location')),
                ...cities.map((c) => DropdownMenuItem<String?>(value: c, child: Text(c))),
              ],
              onChanged: (v) => ref.read(searchProvider.notifier).set(SearchQuery(service: q.service, date: q.date, city: v, minPrice: q.minPrice, maxPrice: q.maxPrice)),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.location_on_outlined, color: C.mauve),
                filled: true, fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _price('Min price (EGP)', _min)),
              const SizedBox(width: 10),
              Expanded(child: _price('Max price (EGP)', _max)),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        PrimaryButton(label: 'Search', onPressed: _search),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProvidersMapScreen())),
          icon: const Icon(Icons.map_outlined, color: C.navy),
          label: const Text('See providers on the map', style: TextStyle(color: C.navy)),
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            side: BorderSide.none,
            minimumSize: const Size(double.infinity, 46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
  }

  Widget _price(String label, TextEditingController c) => Column(children: [
        Text(label, style: const TextStyle(color: C.mauve, fontWeight: FontWeight.w600, fontSize: 13)),
        const SizedBox(height: 6),
        TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            filled: true, fillColor: Colors.white, isDense: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
        ),
      ]);
}

class ResultsScreen extends ConsumerWidget {
  const ResultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(resultsProvider);
    return Scaffold(
      appBar: backBar(title: 'Results'),
      body: results.isEmpty
          ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('No one matches your search. Try another date, location or price range.', textAlign: TextAlign.center, style: TextStyle(color: C.mauve))))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final p in results)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Avatar(name: p.name, size: 64),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                            Row(children: [
                              const Icon(Icons.star, size: 16, color: C.plum),
                              const SizedBox(width: 3),
                              Text(p.ratingCount == 0 ? 'New' : p.rating.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w600)),
                              Text('  ·  ${p.years} yrs experience', style: const TextStyle(color: C.mauve, fontSize: 13)),
                            ]),
                            Text('${p.service.label} · ${p.city}', style: const TextStyle(color: C.mauve, fontSize: 13)),
                          ]),
                        ),
                        Text('From ${p.price} EGP', style: const TextStyle(color: C.plum, fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        for (var i = 0; i < 3; i++)
                          Expanded(child: Container(margin: EdgeInsets.only(right: i < 2 ? 6 : 0), height: 64, decoration: BoxDecoration(color: const Color(0xFFD9D9D9), borderRadius: BorderRadius.circular(8)))),
                      ]),
                      const SizedBox(height: 10),
                      PrimaryButton(label: 'See profile', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProviderDetailScreen(id: p.id)))),
                    ]),
                  ),
              ],
            ),
    );
  }
}

Future<bool?> showBookingSuccess(BuildContext context) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.plum,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 12, 24, 28 + MediaQuery.of(ctx).padding.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(ctx, false)),
          ),
          // Placeholder illustration: replace with your phone-and-hand SVG when you have it.
          Container(
            width: 150, height: 150,
            decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 2), borderRadius: BorderRadius.circular(16)),
            child: const Stack(alignment: Alignment.center, children: [
              Icon(Icons.phone_iphone, size: 110, color: Colors.white),
              Icon(Icons.check_circle, size: 36, color: C.blush),
            ]),
          ),
          const SizedBox(height: 22),
          const Text('Request sent', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          const Text('You’ll be notified when the provider accepts.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 22),
          PrimaryButton(label: 'Go to your checklist', color: C.blush, fg: C.plum, onPressed: () => Navigator.pop(ctx, true)),
        ]),
      ),
    );

class ProviderDetailScreen extends ConsumerStatefulWidget {
  const ProviderDetailScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<ProviderDetailScreen> createState() => _ProviderDetailState();
}

class _ProviderDetailState extends ConsumerState<ProviderDetailScreen> {
  int? _sel;
  DateTime? _day; // day picked on the availability calendar

  Future<void> _book(ProviderInfo info, ServicePackage pkg) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final user = ref.read(sessionProvider);
    var date = _day ?? ref.read(searchProvider).date;
    if (date != null && info.isBusy(date)) {
      toast(context, '${info.name} is not available on ${fmtShort(date)}. Pick another day.');
      date = null;
    }
    if (date == null) {
      var first = today;
      while (info.isBusy(first)) {
        first = first.add(const Duration(days: 1));
      }
      date = await showDatePicker(
        context: context,
        initialDate: first,
        firstDate: today,
        lastDate: DateTime(now.year + 3),
        selectableDayPredicate: (d) => !info.isBusy(d),
      );
    }
    if (date == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 14, minute: 0));
    if (t == null || !mounted) return;
    final time = t.format(context);
    final err = await ref.read(bookingsProvider.notifier).add(info, pkg, date, time, user);
    if (!mounted) return;
    if (err != null) {
      toast(context, err);
      return;
    }
    final goChecklist = await showBookingSuccess(context);
    if (!mounted) return;
    if (goChecklist == true) {
      ref.read(tabProvider.notifier).set(1);
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(providersProvider).firstWhere((p) => p.id == widget.id);
    final sel = (_sel ?? info.featured).clamp(0, info.packages.length - 1).toInt();
    return Scaffold(
      appBar: backBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Center(child: Avatar(name: info.name, path: info.avatarPath, size: 110, ring: true)),
          const SizedBox(height: 10),
          Center(child: Text(info.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
          Center(child: Text(info.address.isEmpty ? info.city : info.address, style: const TextStyle(color: C.mauve))),
          const SizedBox(height: 2),
          Center(child: Text(info.ratingCount == 0 ? 'New  ·  ${info.years} yrs experience' : '★ ${info.rating.toStringAsFixed(1)} (${info.ratingCount})  ·  ${info.years} yrs experience', style: const TextStyle(color: C.mauve, fontSize: 13))),
          const SizedBox(height: 12),
          Row(children: [
            for (final t in info.service.tags)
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
          const Text('Previous work:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 8),
          WorksGallery(works: info.works),
          const SizedBox(height: 16),
          RatingsSection(provider: info),
          if (info.facebook.isNotEmpty || info.instagram.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('Our profiles:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 8),
            Row(children: [
              if (info.facebook.isNotEmpty) Expanded(child: _social('f', 'Facebook', const Color(0xFF1877F2), info.facebook)),
              if (info.facebook.isNotEmpty && info.instagram.isNotEmpty) const SizedBox(width: 10),
              if (info.instagram.isNotEmpty) Expanded(child: _social('in', 'Instagram', const Color(0xFFC13584), info.instagram)),
            ]),
          ],
          const SizedBox(height: 16),
          const Text('Availability:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 4),
          const Text('Tap a free day to choose it for your booking.', style: TextStyle(color: C.mauve, fontSize: 13)),
          const SizedBox(height: 8),
          AvailabilityCalendar(
            booked: info.bookedDays,
            off: info.offDays,
            selected: _day,
            onTapDay: (d) {
              if (info.isBusy(d)) {
                toast(context, '${info.name} is not available on ${fmtShort(d)}.');
                return;
              }
              setState(() => _day = d);
              toast(context, 'Selected ${fmtShort(d)}. Choose a package and tap Book now.');
            },
          ),
          const SizedBox(height: 16),
          const Text('Our packages:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          const SizedBox(height: 8),
          for (var i = 0; i < info.packages.length; i++)
            GestureDetector(
              onTap: () => setState(() => _sel = i),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Icon(sel == i ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: C.mauve),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(info.packages[i].name, style: const TextStyle(fontWeight: FontWeight.w700, color: C.mauve)),
                      Text(info.packages[i].summary(info.service), style: const TextStyle(color: C.mauve, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text('${info.packages[i].price} EGP', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 4),
          const Center(child: Text('Payment is made directly with the provider.', style: TextStyle(color: C.mauve, fontSize: 13))),
          const SizedBox(height: 10),
          PrimaryButton(label: 'Book now', onPressed: () => _book(info, info.packages[sel])),
        ],
      ),
    );
  }

  Widget _social(String mark, String label, Color markColor, String value) => InkWell(
        onTap: () => toast(context, '$label: $value'),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(color: const Color(0xFFCDAAB0), borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            CircleAvatar(radius: 11, backgroundColor: Colors.white, child: Text(mark, style: const TextStyle(color: C.plum, fontWeight: FontWeight.w800, fontSize: 11))),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
          ]),
        ),
      );
}

// ------------------------------------------------------------- Profile

class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider);
    final bookings = ref.watch(myBookingsProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: GestureDetector(
            onTap: () async {
              final img = await pickImageData(maxWidth: 320);
              if (img == null) return;
              final err = await ref.read(sessionProvider.notifier).save((u) => u.copyWith(avatarPath: img));
              if (context.mounted) toast(context, err ?? 'Profile photo saved');
            },
            child: Avatar(name: user.name, path: user.avatarPath, size: 110, ring: true),
          ),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: () async {
              final v = await askText(context, 'Your name', user.name);
              if (v != null && v.isNotEmpty) ref.read(sessionProvider.notifier).update((u) => u.copyWith(name: v));
            },
          ),
          Text(user.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ]),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Expanded(
              child: _editable(
                'Wedding date',
                user.weddingDate == null ? 'Set date' : fmtDate(user.weddingDate!),
                () => pickWeddingDate(context, ref),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _editable(
                'Wedding location',
                user.weddingLocation.isEmpty ? 'Set location' : user.weddingLocation,
                () async {
                  final v = await askText(context, 'Wedding location', user.weddingLocation);
                  if (v != null) ref.read(sessionProvider.notifier).update((u) => u.copyWith(weddingLocation: v));
                },
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        const Text('My reservations:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17)),
        const SizedBox(height: 8),
        if (bookings.isEmpty) const Text('Nothing booked yet.', style: TextStyle(color: C.mauve)),
        for (final b in bookings)
          BookingCard(
            booking: b,
            onProfile: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProviderDetailScreen(id: b.provider.id))),
            onCancel: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Cancel this reservation?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cancel it')),
                  ],
                ),
              );
              if (ok != true) return;
              final err = await ref.read(bookingsProvider.notifier).cancel(b.id);
              if (err != null && context.mounted) toast(context, err);
            },
          ),
        const SizedBox(height: 8),
        const AccountActions(),
      ],
    );
  }

  Widget _editable(String label, String value, VoidCallback onTap) => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(label, style: const TextStyle(color: C.mauve, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(width: 4),
          const Icon(Icons.edit_outlined, size: 13, color: C.mauve),
        ]),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(color: C.blush, borderRadius: BorderRadius.circular(10)),
            child: Text(value, textAlign: TextAlign.center, style: const TextStyle(color: C.mauve, fontWeight: FontWeight.w600)),
          ),
        ),
      ]);
}
