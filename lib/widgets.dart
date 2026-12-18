import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'models.dart';
import 'helpers.dart';
import 'theme.dart';

/// Picks a photo, shrinks it and returns it as a `data:` URI. Small photos
/// like this are saved straight into Firestore (no Firebase Storage needed)
/// and show the same way on Android, iOS and the web.
Future<String?> pickImageData({ImageSource source = ImageSource.gallery, double maxWidth = 640}) async {
  final x = await ImagePicker().pickImage(source: source, maxWidth: maxWidth, imageQuality: 60);
  if (x == null) return null;
  final bytes = await x.readAsBytes();
  return 'data:image/jpeg;base64,${base64Encode(bytes)}';
}

final _memCache = <String, MemoryImage>{};

/// Image for a saved photo: a `data:` URI, a web URL, or (old data) a local file path.
ImageProvider? imageFrom(String? src) {
  if (src == null || src.isEmpty) return null;
  if (src.startsWith('data:')) {
    return _memCache.putIfAbsent(
        src, () => MemoryImage(base64Decode(src.substring(src.indexOf(',') + 1))));
  }
  if (kIsWeb || src.startsWith('http')) return NetworkImage(src);
  return FileImage(File(src));
}

AppBar backBar({String? title}) => AppBar(
      title: title == null
          ? null
          : Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 20)),
    );

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.color,
    this.fg,
    this.compact = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color, fg;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: compact ? null : double.infinity,
      height: compact ? 40 : 50,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color ?? C.navy,
          foregroundColor: fg ?? Colors.white,
          disabledBackgroundColor: C.grey,
          disabledForegroundColor: Colors.white,
          elevation: 0,
          padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
            Text(label),
          ],
        ),
      ),
    );
  }
}

class AppField extends StatefulWidget {
  const AppField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.obscure = false,
    this.keyboard,
    this.validator,
    this.maxLength,
    this.formatters,
  });
  final String label, hint;
  final TextEditingController controller;
  final bool obscure;
  final TextInputType? keyboard;
  final String? Function(String?)? validator;
  final int? maxLength;
  final List<TextInputFormatter>? formatters;

  @override
  State<AppField> createState() => _AppFieldState();
}

class _AppFieldState extends State<AppField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(height: 6),
          TextFormField(
            controller: widget.controller,
            obscureText: _hidden,
            keyboardType: widget.keyboard,
            validator: widget.validator,
            maxLength: widget.maxLength,
            inputFormatters: widget.formatters,
            decoration: InputDecoration(
              counterText: '',
              hintText: widget.hint,
              hintStyle: const TextStyle(color: C.grey, fontSize: 14),
              filled: true,
              fillColor: C.field,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              suffixIcon: widget.obscure
                  ? IconButton(
                      icon: Icon(_hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.path, this.size = 56, this.ring = false});
  final String name;
  final String? path;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final img = imageFrom(path);
    final avatar = CircleAvatar(
      radius: size / 2,
      backgroundColor: C.blush,
      backgroundImage: img,
      child: img == null
          ? Text(name.isEmpty ? '?' : name[0].toUpperCase(),
              style: TextStyle(fontSize: size / 2.4, fontWeight: FontWeight.w700, color: C.plum))
          : null,
    );
    if (!ring) return avatar;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.plum, width: 4)),
      child: avatar,
    );
  }
}

class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.height = 190});
  final Widget child;
  final double height;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DashPainter(),
        child: SizedBox(width: double.infinity, height: height, child: child),
      );
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = C.mauve
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)));
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

String statusLabel(BookingStatus s) => switch (s) {
      BookingStatus.pending => 'Pending',
      BookingStatus.confirmed => 'Confirmed',
      BookingStatus.rejected => 'Declined',
      BookingStatus.finished => 'Finished',
      BookingStatus.cancelled => 'Cancelled',
    };

class ContactLine extends StatelessWidget {
  const ContactLine({super.key, required this.phone});
  final String phone;

  Widget _pill(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: C.blush, borderRadius: BorderRadius.circular(16)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: C.plum),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(color: C.plum, fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          InkWell(
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: phone));
              if (context.mounted) toast(context, 'Number copied');
            },
            child: Text(phone, style: const TextStyle(color: C.plum, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          _pill(Icons.call_outlined, 'Call', () => callNumber(context, phone)),
          _pill(Icons.chat_outlined, 'WhatsApp', () => whatsappNumber(context, phone)),
        ]),
      );
}

class BookingCard extends StatelessWidget {
  const BookingCard({super.key, required this.booking, this.onProfile, this.onCancel});
  final Booking booking;
  final VoidCallback? onProfile, onCancel;

  @override
  Widget build(BuildContext context) {
    final p = booking.provider;
    final inactive = !booking.isActive;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(name: p.name, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p.service.label} with ${p.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${fmtDate(booking.date)} · ${booking.time}', style: const TextStyle(color: C.mauve, fontSize: 13)),
                if (booking.status == BookingStatus.confirmed && p.phone.isNotEmpty) ContactLine(phone: p.phone),
                const SizedBox(height: 8),
                if (inactive)
                  Text(statusLabel(booking.status), style: const TextStyle(color: C.grey, fontWeight: FontWeight.w600))
                else if (onProfile != null || onCancel != null)
                  Row(children: [
                    if (onProfile != null) PrimaryButton(label: 'Profile', onPressed: onProfile, compact: true),
                    if (onCancel != null) ...[
                      const SizedBox(width: 8),
                      PrimaryButton(label: 'Cancel', onPressed: onCancel, compact: true, color: C.blush, fg: C.plum),
                    ],
                  ])
                else
                  _StatusChip(booking.status),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final BookingStatus status;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: C.grey, borderRadius: BorderRadius.circular(8)),
        child: Text(statusLabel(status),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      );
}
