import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../helpers.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';

enum _Act { none, decide, alternative, rate }

class _N {
  const _N(this.id, this.title, this.body, this.time, this.icon, this.bg, this.fg, this.isNew,
      [this.act = _Act.none, this.booking]);
  final String id, title, body, time;
  final IconData icon;
  final Color bg, fg;
  final bool isNew;
  final _Act act;
  final Booking? booking;
}

const _greenBg = Color(0xFFDDEFE0), _greenFg = Color(0xFF2E7D32);
const _redBg = Color(0xFFF9DADA), _redFg = Color(0xFFC62828);
const _goldBg = Color(0xFFFFF1C9), _goldFg = Color(0xFFB7791F);

/// "Today", "Tomorrow", "In 5 days", "3 days ago" for a booking date.
String _when(DateTime d) {
  final now = DateTime.now();
  final days = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  if (days == -1) return 'Yesterday';
  return days > 0 ? 'In $days days' : '${-days} days ago';
}

bool _past(DateTime d) {
  final now = DateTime.now();
  return DateTime(d.year, d.month, d.day).isBefore(DateTime(now.year, now.month, now.day));
}

bool _soon(DateTime d) {
  final now = DateTime.now();
  final days = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  return days >= 0 && days <= 7;
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key, required this.role});
  final Role role;
  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsState();
}

class _NotificationsState extends ConsumerState<NotificationsScreen> {
  /// Notifications the user has already opened (this visit).
  final Set<String> _read = {};
  final Set<String> _rated = {};

  /// Built from the user's real bookings (Firestore when connected).
  List<_N> _items() {
    final out = <_N>[];
    if (widget.role == Role.provider) {
      final owner = ref.watch(ownerProvider);
      final list = [...ref.watch(ownerBookingsProvider)]..sort((a, b) => a.date.compareTo(b.date));
      for (final b in list) {
        final where = b.brideAddress.isEmpty ? '' : ' in ${b.brideAddress}';
        switch (b.status) {
          case BookingStatus.pending:
            out.add(_N('req-${b.id}', 'New booking request',
                '${b.brideName} requested your ${owner.service.label.toLowerCase()} (${b.package.name}) on ${fmtShort(b.date)} at ${b.time}$where.',
                _when(b.date), Icons.add, C.blush, C.plum, true, _Act.decide, b));
          case BookingStatus.confirmed:
            if (_soon(b.date)) {
              out.add(_N('rem-${b.id}', 'Appointment reminder',
                  'You have a booking with ${b.brideName} on ${fmtShort(b.date)} at ${b.time}$where.',
                  _when(b.date), Icons.calendar_today_outlined, C.blush, C.plum, true));
            }
          case BookingStatus.cancelled:
            out.add(_N('can-${b.id}', 'Booking cancelled',
                '${b.brideName} cancelled the booking on ${fmtShort(b.date)}.',
                _when(b.date), Icons.cancel_outlined, _redBg, _redFg, false));
          default:
            break;
        }
      }
      return out;
    }
    final mine = [...ref.watch(myBookingsProvider)]..sort((a, b) => a.date.compareTo(b.date));
    for (final b in mine) {
      final who = b.provider.name;
      switch (b.status) {
        case BookingStatus.pending:
          out.add(_N('pen-${b.id}', 'Request sent',
              'Waiting for $who to reply to your booking on ${fmtShort(b.date)} at ${b.time}.',
              _when(b.date), Icons.hourglass_empty, C.blush, C.plum, false));
        case BookingStatus.confirmed:
          if (_past(b.date)) {
            out.add(_N('rate-${b.id}', 'Rate your experience',
                'How was $who? Your rating helps other brides.',
                _when(b.date), Icons.star_border, _goldBg, _goldFg, true, _Act.rate, b));
          } else {
            out.add(_N('acc-${b.id}', 'Booking accepted',
                '$who accepted your booking on ${fmtShort(b.date)} at ${b.time}.',
                _when(b.date), Icons.check_circle_outline, _greenBg, _greenFg, true));
            if (_soon(b.date)) {
              out.add(_N('rem-${b.id}', 'Appointment reminder',
                  'Your appointment with $who is ${_when(b.date).toLowerCase()} at ${b.time}.',
                  _when(b.date), Icons.calendar_today_outlined, C.blush, C.plum, true));
            }
          }
        case BookingStatus.rejected:
          out.add(_N('dec-${b.id}', 'Booking declined',
              '$who can\u2019t make ${fmtShort(b.date)}. Don\u2019t worry, find another ${b.provider.service.label.toLowerCase()}.',
              _when(b.date), Icons.cancel_outlined, _redBg, _redFg, true, _Act.alternative, b));
        case BookingStatus.finished:
          out.add(_N('rate-${b.id}', 'Rate your experience',
              'Your booking with $who is finished. How was it?',
              _when(b.date), Icons.star_border, _goldBg, _goldFg, true, _Act.rate, b));
        case BookingStatus.cancelled:
          break;
      }
    }
    return out;
  }

  Future<void> _rate(Booking b) async {
    final stars = await showRatingSheet(context, b.provider.name);
    if (stars == null || !mounted) return;
    final err = await ref
        .read(providersProvider.notifier)
        .rate(b, stars, ref.read(sessionProvider).name);
    if (!mounted) return;
    if (err != null) {
      toast(context, err);
      return;
    }
    setState(() {
      _rated.add(b.id);
      _read.add('rate-${b.id}');
    });
    toast(context, 'Thanks for rating ${b.provider.name}!');
  }

  Future<void> _decide(Booking b, bool accept) async {
    final err = await ref
        .read(bookingsProvider.notifier)
        .setStatus(b.id, accept ? BookingStatus.confirmed : BookingStatus.rejected);
    if (!mounted) return;
    toast(context, err ?? (accept ? 'Booking accepted' : 'Booking declined'));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    final today = items.where((n) => n.isNew).toList();
    final earlier = items.where((n) => !n.isNew).toList();
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(children: [
              CircleAvatar(backgroundColor: Colors.white, child: IconButton(icon: const Icon(Icons.arrow_back, color: C.navy), onPressed: () => Navigator.pop(context))),
              const SizedBox(width: 12),
              const Text('Notifications', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() => _read.addAll(items.map((n) => n.id))),
                child: const Text('Mark all read', style: TextStyle(color: C.plum, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ]),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: Text('No notifications yet.', style: TextStyle(color: C.mauve))),
              ),
            if (today.isNotEmpty) _section('New'),
            for (final n in today) _card(n),
            if (earlier.isNotEmpty) _section('Earlier'),
            for (final n in earlier) _card(n),
          ],
        ),
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Text(t, style: const TextStyle(color: C.mauve, fontWeight: FontWeight.w600)),
      );

  Widget _card(_N n) {
    final unread = n.isNew && !_read.contains(n.id);
    return GestureDetector(
      onTap: () => setState(() => _read.add(n.id)),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: unread ? const Color(0xFFFBE6EA) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.blush),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(radius: 20, backgroundColor: n.bg, child: Icon(n.icon, color: n.fg, size: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (unread) const Padding(padding: EdgeInsets.only(right: 6), child: CircleAvatar(radius: 4, backgroundColor: C.plum)),
                Expanded(child: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                Text(n.time, style: const TextStyle(color: C.grey, fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              Text(n.body, style: const TextStyle(color: C.mauve, fontSize: 14)),
              if (n.act == _Act.decide) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _decide(n.booking!, false),
                      style: OutlinedButton.styleFrom(side: const BorderSide(color: C.plum), foregroundColor: C.plum, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                      child: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _decide(n.booking!, true),
                      style: ElevatedButton.styleFrom(backgroundColor: C.plum, foregroundColor: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                      child: const Text('Accept'),
                    ),
                  ),
                ]),
              ],
              if (n.act == _Act.rate && !_rated.contains(n.booking!.id)) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => _rate(n.booking!),
                    style: ElevatedButton.styleFrom(backgroundColor: C.plum, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                    child: const Text('Rate now', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
              if (n.act == _Act.alternative) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      ref.read(searchProvider.notifier).setService(n.booking!.provider.service);
                      ref.read(tabProvider.notifier).set(2);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: C.plum, foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                    child: const Text('Find an alternative', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

Future<int?> showRatingSheet(BuildContext context, String name) => showModalBottomSheet<int>(
      context: context,
      backgroundColor: C.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        int stars = 0;
        return StatefulBuilder(
          builder: (ctx, setS) => Padding(
            padding: EdgeInsets.fromLTRB(24, 22, 24, 24 + MediaQuery.of(ctx).padding.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('How was $name?', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    icon: Icon(i <= stars ? Icons.star : Icons.star_border, color: C.plum, size: 38),
                    onPressed: () => setS(() => stars = i),
                  ),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: stars == 0 ? null : () => Navigator.pop(ctx, stars),
                  style: ElevatedButton.styleFrom(backgroundColor: C.navy, foregroundColor: Colors.white, disabledBackgroundColor: C.grey, disabledForegroundColor: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                  child: const Text('Submit', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
          ),
        );
      },
    );
