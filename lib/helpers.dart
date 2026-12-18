import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'state.dart';

String fmtDate(DateTime d) => DateFormat('EEE, d MMM yyyy').format(d);
String fmtShort(DateTime d) => DateFormat('d/M/yyyy').format(d);

Future<void> pickWeddingDate(BuildContext context, WidgetRef ref) async {
  final now = DateTime.now();
  final cur = ref.read(sessionProvider).weddingDate;
  final initial = (cur != null && !cur.isBefore(now)) ? cur : now.add(const Duration(days: 90));
  final d = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: now,
    lastDate: DateTime(now.year + 5),
  );
  if (d != null) ref.read(sessionProvider.notifier).update((u) => u.copyWith(weddingDate: d));
}

Future<String?> askText(BuildContext context, String title, String initial) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
      ],
    ),
  );
}

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

/// Converts an Egyptian mobile number (01012345678) to international digits (201012345678).
String toIntl(String phone) {
  var d = phone.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('0020')) d = d.substring(2);
  if (d.startsWith('20')) return d;
  if (d.startsWith('0')) d = d.substring(1);
  return '20$d';
}

Future<void> _open(BuildContext context, Uri uri) async {
  var ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) toast(context, 'Couldn’t open that app on this device.');
}

Future<void> callNumber(BuildContext context, String phone) => _open(context, Uri.parse('tel:+${toIntl(phone)}'));

Future<void> whatsappNumber(BuildContext context, String phone) =>
    _open(context, Uri.parse('https://wa.me/${toIntl(phone)}'));
