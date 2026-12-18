import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

import 'models.dart';
import 'theme.dart';

/// Month calendar of a provider's availability.
///
///  - booked days (accepted bookings): filled plum circle, not selectable
///  - days off (closed by the provider): grey and crossed out
///  - past days: disabled
///
/// Brides see it read-only on the provider page; the provider taps days on
/// their own calendar ([onTapDay]).
class AvailabilityCalendar extends StatefulWidget {
  const AvailabilityCalendar({
    super.key,
    required this.booked,
    required this.off,
    this.onTapDay,
    this.selected,
  });

  final Set<String> booked, off;
  final void Function(DateTime day)? onTapDay;
  final DateTime? selected;

  @override
  State<AvailabilityCalendar> createState() => _AvailabilityCalendarState();
}

class _AvailabilityCalendarState extends State<AvailabilityCalendar> {
  DateTime _focused = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    Widget cell(DateTime d, {required Color bg, required Color fg, bool strike = false}) => Center(
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Text(
              '${d.day}',
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                decoration: strike ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
        );

    return Column(children: [
      Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        child: TableCalendar(
          firstDay: DateTime(now.year - 1),
          lastDay: DateTime(now.year + 3),
          focusedDay: _focused,
          rowHeight: 44,
          headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true),
          availableGestures: AvailableGestures.horizontalSwipe,
          selectedDayPredicate: (d) => widget.selected != null && isSameDay(d, widget.selected),
          enabledDayPredicate: (d) => !d.isBefore(today),
          onDaySelected: widget.onTapDay == null
              ? null
              : (sel, foc) {
                  setState(() => _focused = foc);
                  widget.onTapDay!(sel);
                },
          onPageChanged: (f) => _focused = f,
          calendarStyle: const CalendarStyle(
            todayDecoration: BoxDecoration(color: C.blush, shape: BoxShape.circle),
            todayTextStyle: TextStyle(color: C.navy),
            selectedDecoration: BoxDecoration(color: C.navy, shape: BoxShape.circle),
          ),
          calendarBuilders: CalendarBuilders(
            prioritizedBuilder: (ctx, d, focused) {
              if (d.isBefore(today)) return null;
              final k = dayKey(d);
              if (widget.booked.contains(k)) return cell(d, bg: C.plum, fg: Colors.white);
              if (widget.off.contains(k)) {
                return cell(d, bg: const Color(0xFFE0E0E0), fg: C.grey, strike: true);
              }
              return null;
            },
          ),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 4, children: [
        _legend(C.plum, 'Booked'),
        _legend(const Color(0xFFE0E0E0), 'Day off'),
        _legend(Colors.white, 'Available', border: true),
      ]),
    ]);
  }

  Widget _legend(Color c, String t, {bool border = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: border ? Border.all(color: C.grey) : null,
          ),
        ),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 12, color: C.mauve)),
      ]);
}
