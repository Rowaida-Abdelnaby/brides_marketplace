import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../main.dart' show firebaseReady;
import '../models.dart';
import '../provider_repo.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'bride.dart';

/// Map with a pin for every photographer / makeup artist that has a saved
/// location. Tap a pin, then tap its info bubble to open the profile.
class ProvidersMapScreen extends ConsumerStatefulWidget {
  const ProvidersMapScreen({super.key});

  @override
  ConsumerState<ProvidersMapScreen> createState() => _ProvidersMapState();
}

class _ProvidersMapState extends ConsumerState<ProvidersMapScreen> {
  ServiceType? _filter; // null = show everyone
  GoogleMapController? _controller;
  String _lastFitKey = '';

  static const _egypt = CameraPosition(target: LatLng(30.0444, 31.2357), zoom: 6);

  Set<Marker> _markers(List<ProviderInfo> list) => {
        for (final p in list)
          Marker(
            markerId: MarkerId(p.id),
            position: LatLng(p.latitude!, p.longitude!),
            icon: BitmapDescriptor.defaultMarkerWithHue(
                p.service == ServiceType.makeup
                    ? BitmapDescriptor.hueRose
                    : BitmapDescriptor.hueAzure),
            infoWindow: InfoWindow(
              title: p.name,
              snippet: '${p.service.label} · ${p.city}  (tap to open)',
              onTap: () => _open(p),
            ),
          ),
      };

  void _open(ProviderInfo p) {
    final local = ref.read(providersProvider).where((x) => x.id == p.id);
    if (local.isEmpty || local.first.packages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${p.name} has no packages yet.')),
      );
      return;
    }
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => ProviderDetailScreen(id: p.id)));
  }

  /// Zooms the camera so every visible pin is on screen.
  void _fit(List<ProviderInfo> list) {
    final c = _controller;
    if (c == null || list.isEmpty) return;
    final key = '${_filter?.name}-${list.map((p) => p.id).join(',')}';
    if (key == _lastFitKey) return;
    _lastFitKey = key;
    var minLat = list.first.latitude!, maxLat = minLat;
    var minLng = list.first.longitude!, maxLng = minLng;
    for (final p in list) {
      if (p.latitude! < minLat) minLat = p.latitude!;
      if (p.latitude! > maxLat) maxLat = p.latitude!;
      if (p.longitude! < minLng) minLng = p.longitude!;
      if (p.longitude! > maxLng) maxLng = p.longitude!;
    }
    Future<void>.delayed(const Duration(milliseconds: 300), () async {
      try {
        if (list.length == 1 || (minLat == maxLat && minLng == maxLng)) {
          await c.animateCamera(
              CameraUpdate.newLatLngZoom(LatLng(minLat, minLng), 13));
        } else {
          await c.animateCamera(CameraUpdate.newLatLngBounds(
              LatLngBounds(
                  southwest: LatLng(minLat, minLng),
                  northeast: LatLng(maxLat, maxLng)),
              70));
        }
      } catch (_) {/* map not ready yet; ignore */}
    });
  }

  Widget _chip(String label, ServiceType? value) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _filter == value,
          selectedColor: C.blush,
          backgroundColor: Colors.white,
          onSelected: (_) => setState(() => _filter = value),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(providerPinsProvider);
    return Scaffold(
      appBar: backBar(title: 'Providers on the map'),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Could not load providers.\n$e',
                textAlign: TextAlign.center,
                style: const TextStyle(color: C.mauve)),
          ),
        ),
        data: (all) {
          final list = all
              .where((p) =>
                  p.hasLocation && (_filter == null || p.service == _filter))
              .toList();
          WidgetsBinding.instance.addPostFrameCallback((_) => _fit(list));
          return Stack(children: [
            Positioned.fill(
              child: GoogleMap(
                initialCameraPosition: _egypt,
                markers: _markers(list),
                onMapCreated: (c) {
                  _controller = c;
                  _fit(list);
                },
                myLocationButtonEnabled: false,
                mapToolbarEnabled: false,
              ),
            ),
            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _chip('All', null),
                  _chip('Makeup artists', ServiceType.makeup),
                  _chip('Photographers', ServiceType.photographer),
                ]),
              ),
            ),
            if (list.isEmpty)
              Positioned(
                left: 24,
                right: 24,
                bottom: 24,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12)),
                  child: const Text(
                      'No providers with a saved location yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C.mauve)),
                ),
              ),
            if (!firebaseReady)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 4,
                child: Center(
                  child: Text('Demo data (Firestore not connected)',
                      style: TextStyle(fontSize: 11, color: C.navy)),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
