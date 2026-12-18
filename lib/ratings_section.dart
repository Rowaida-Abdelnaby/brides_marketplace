import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'helpers.dart';
import 'models.dart';
import 'state.dart';
import 'theme.dart';

/// "Ratings" block on a provider's page: average, stars breakdown and the
/// latest ratings (bride name, stars, date). Stars only, no written reviews.
class RatingsSection extends ConsumerStatefulWidget {
  const RatingsSection({super.key, required this.provider});
  final ProviderInfo provider;

  @override
  ConsumerState<RatingsSection> createState() => _RatingsSectionState();
}

class _RatingsSectionState extends ConsumerState<RatingsSection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.provider;
    final list = ref.watch(ratingsProvider(p.id)).valueOrNull ?? const <Rating>[];
    final count = list.isNotEmpty ? list.length : p.ratingCount;
    final avg = list.isNotEmpty
        ? list.map((r) => r.stars).reduce((a, b) => a + b) / list.length
        : p.rating;
    final byStar = {for (var s = 1; s <= 5; s++) s: list.where((r) => r.stars == s).length};
    final shown = _all ? list : list.take(3).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Ratings:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        child: count == 0
            ? const Row(children: [
                Icon(Icons.star_border, color: C.plum),
                SizedBox(width: 8),
                Expanded(
                  child: Text('No ratings yet. Brides can rate after their booking.',
                      style: TextStyle(color: C.mauve)),
                ),
              ])
            : Column(children: [
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Column(children: [
                    Text(avg.toStringAsFixed(1),
                        style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: C.navy)),
                    _stars(avg, 16),
                    const SizedBox(height: 2),
                    Text('$count rating${count == 1 ? '' : 's'}',
                        style: const TextStyle(color: C.mauve, fontSize: 12)),
                  ]),
                  const SizedBox(width: 18),
                  if (list.isNotEmpty)
                    Expanded(
                      child: Column(children: [
                        for (var s = 5; s >= 1; s--)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(children: [
                              SizedBox(width: 12, child: Text('$s', style: const TextStyle(fontSize: 12))),
                              const Icon(Icons.star, size: 12, color: C.plum),
                              const SizedBox(width: 6),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: byStar[s]! / list.length,
                                    minHeight: 7,
                                    backgroundColor: C.blush,
                                    color: C.plum,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 18,
                                child: Text('${byStar[s]}',
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(fontSize: 12, color: C.mauve)),
                              ),
                            ]),
                          ),
                      ]),
                    ),
                ]),
                if (shown.isNotEmpty) ...[
                  const Divider(height: 22),
                  for (final r in shown)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: C.blush,
                          child: Text(
                            r.brideName.isEmpty ? '?' : r.brideName[0].toUpperCase(),
                            style: const TextStyle(color: C.plum, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(r.brideName, style: const TextStyle(fontWeight: FontWeight.w600)),
                            if (r.date != null)
                              Text(fmtShort(r.date!), style: const TextStyle(color: C.grey, fontSize: 12)),
                          ]),
                        ),
                        _stars(r.stars.toDouble(), 15),
                      ]),
                    ),
                  if (list.length > 3)
                    TextButton(
                      onPressed: () => setState(() => _all = !_all),
                      child: Text(_all ? 'Show less' : 'Show all ${list.length} ratings',
                          style: const TextStyle(color: C.plum, fontWeight: FontWeight.w700)),
                    ),
                ],
              ]),
      ),
    ]);
  }

  Widget _stars(double v, double size) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            v >= i ? Icons.star : (v >= i - 0.5 ? Icons.star_half : Icons.star_border),
            color: C.plum,
            size: size,
          ),
      ]);
}
