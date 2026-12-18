import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

/// Most work photos a provider can keep. Photos are stored inside the
/// provider's Firestore document (max 1 MB), each one is ~50-80 KB.
const maxWorks = 9;

/// Grid of a provider's work photos. Tapping a photo opens it full screen.
/// With [onAdd] an "add" tile is shown (the provider's own profile), and
/// with [onDelete] the viewer gets a delete button.
class WorksGallery extends StatelessWidget {
  const WorksGallery({super.key, required this.works, this.onAdd, this.onDelete});
  final List<String> works;
  final VoidCallback? onAdd;
  final void Function(int index)? onDelete;

  @override
  Widget build(BuildContext context) {
    final canAdd = onAdd != null && works.length < maxWorks;
    final count = works.length + (canAdd ? 1 : 0);
    if (count == 0) {
      return Container(
        height: 84,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: const Color(0xFFEDEAEE), borderRadius: BorderRadius.circular(10)),
        child: const Text('No photos yet.', style: TextStyle(color: C.mauve)),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: count,
      itemBuilder: (context, i) {
        if (i == works.length) {
          return InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFEDEAEE),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: C.mauve.withValues(alpha: 0.4)),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.add_photo_alternate_outlined, color: C.plum),
                const SizedBox(height: 4),
                Text('${works.length}/$maxWorks', style: const TextStyle(color: C.mauve, fontSize: 12)),
              ]),
            ),
          );
        }
        return GestureDetector(
          onTap: () => openPhotoViewer(context, works, i, onDelete: onDelete),
          child: Hero(
            tag: 'work-$i-${works[i].hashCode}',
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: const Color(0xFFD9D9D9), borderRadius: BorderRadius.circular(10)),
              child: Image(image: imageFrom(works[i])!, fit: BoxFit.cover),
            ),
          ),
        );
      },
    );
  }
}

/// Full-screen photo viewer: swipe between photos, pinch or double-tap to zoom.
Future<void> openPhotoViewer(BuildContext context, List<String> photos, int start,
        {void Function(int index)? onDelete}) =>
    Navigator.of(context).push(PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, __, ___) => _PhotoViewer(photos: photos, start: start, onDelete: onDelete),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.photos, required this.start, this.onDelete});
  final List<String> photos;
  final int start;
  final void Function(int index)? onDelete;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _page = PageController(initialPage: widget.start);
  late int _index = widget.start;
  final _zoom = TransformationController();
  TapDownDetails? _tap;

  @override
  void dispose() {
    _page.dispose();
    _zoom.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_zoom.value.getMaxScaleOnAxis() > 1.01) {
      _zoom.value = Matrix4.identity();
    } else {
      final p = _tap?.localPosition ?? Offset.zero;
      _zoom.value = Matrix4.identity()
        ..translateByDouble(-p.dx * 1.5, -p.dy * 1.5, 0, 1)
        ..scaleByDouble(2.5, 2.5, 2.5, 1);
    }
    setState(() {});
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this photo?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    widget.onDelete!(_index);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.photos.length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        PageView.builder(
          controller: _page,
          // No swiping while zoomed in, so dragging moves the photo instead.
          physics: _zoom.value.getMaxScaleOnAxis() > 1.01
              ? const NeverScrollableScrollPhysics()
              : const PageScrollPhysics(),
          itemCount: n,
          onPageChanged: (i) => setState(() {
            _index = i;
            _zoom.value = Matrix4.identity();
          }),
          itemBuilder: (_, i) => GestureDetector(
            onDoubleTapDown: (d) => _tap = d,
            onDoubleTap: _toggleZoom,
            child: InteractiveViewer(
              transformationController: i == _index ? _zoom : null,
              minScale: 1,
              maxScale: 5,
              onInteractionEnd: (_) => setState(() {}),
              child: Center(
                child: Hero(
                  tag: 'work-$i-${widget.photos[i].hashCode}',
                  child: Image(image: imageFrom(widget.photos[i])!, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: [
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(context),
              ),
              const Spacer(),
              Text('${_index + 1} / $n', style: const TextStyle(color: Colors.white, fontSize: 16)),
              const Spacer(),
              if (widget.onDelete != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.white, size: 26),
                  onPressed: _delete,
                )
              else
                const SizedBox(width: 48),
            ]),
          ),
        ),
        if (n > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 24,
            child: SafeArea(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < n; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == _index ? Colors.white : Colors.white38,
                    ),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}
