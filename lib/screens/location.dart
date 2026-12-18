import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../helpers.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'bride.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../geocoding.dart';

class LocationIntroScreen extends StatelessWidget {
  const LocationIntroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: backBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              SvgPicture.asset('assets/images/map.svg', height: 170),
              const SizedBox(height: 20),
              const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Set your location',
                      style: TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w700))),
              const SizedBox(height: 6),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                    'Please allow location access so we can find artists near you.',
                    style: TextStyle(color: C.mauve)),
              ),
              const SizedBox(height: 28),
              PrimaryButton(
                label: 'Use current location',
                icon: Icons.my_location,
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const MapConfirmScreen(initial: ''))),
              ),
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('or', style: TextStyle(color: C.mauve))),
              _ManualButton(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManualButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: () async {
          final v = await askText(context, 'Enter your address', '');
          if (v != null && v.isNotEmpty && context.mounted) {
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => MapConfirmScreen(initial: v)));
          }
        },
        icon: const Icon(Icons.search, color: C.navy),
        label: const Text('Enter it myself', style: TextStyle(color: C.navy)),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: BorderSide.none,
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 28),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
}

class MapConfirmScreen extends ConsumerStatefulWidget {
  const MapConfirmScreen({super.key, required this.initial});
  final String initial;

  @override
  ConsumerState<MapConfirmScreen> createState() => _MapConfirmState();
}

class _MapConfirmState extends ConsumerState<MapConfirmScreen> {
  // Empty until the first address lookup finishes (or the user types one).
  late String _address = widget.initial;
  String _city = '';
  bool _loadingAddress = false;
  int _geoToken = 0; // ignore out-of-date lookups when the user taps fast
  LatLng _selectedPoint = const LatLng(30.7865, 31.0004);
  GoogleMapController? _mapController;

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
  }

  Future<void> _loadCurrentLocation() async {
    try {
      final permission = await Geolocator.requestPermission();

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission was denied.')),
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;

      final point = LatLng(position.latitude, position.longitude);
      setState(() => _selectedPoint = point);

      await _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(point, 15),
      );
      // Typed addresses stay as the user wrote them; GPS gets a real address.
      if (widget.initial.isEmpty) await _resolveAddress(point);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not get your location: $error')),
      );
    }
  }

  /// Reverse geocoding: turns the pin's coordinates into address + city.
  Future<void> _resolveAddress(LatLng point) async {
    final token = ++_geoToken;
    setState(() => _loadingAddress = true);
    final place = await reverseGeocode(point);
    if (!mounted || token != _geoToken) return;
    setState(() {
      _loadingAddress = false;
      if (place != null) {
        _address = place.address;
        _city = place.city;
      } else {
        _address =
            '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
        _city = '';
      }
    });
    if (place == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Could not look up the address. You can edit it with the pencil.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        body: SizedBox.expand(
      child: Stack(
        children: [
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _selectedPoint,
                zoom: 14,
              ),
              onMapCreated: (controller) {
                _mapController = controller;
              },
              markers: {
                Marker(
                  markerId: const MarkerId('selected-location'),
                  position: _selectedPoint,
                  infoWindow: InfoWindow(
                      title: _address.isEmpty ? 'Selected location' : _address),
                ),
              },
              onTap: (point) {
                setState(() => _selectedPoint = point);
                _resolveAddress(point);
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                  backgroundColor: Colors.white,
                  child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: C.navy),
                      onPressed: () => Navigator.pop(context))),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    const Icon(Icons.location_on_outlined),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                _loadingAddress
                                    ? 'Finding address...'
                                    : (_address.isEmpty
                                        ? 'Tap the map to choose your location'
                                        : _address),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            Text(
                                _city.isEmpty
                                    ? 'Selected location'
                                    : _city,
                                style: const TextStyle(
                                    color: C.mauve, fontSize: 12)),
                          ]),
                    ),
                    if (_loadingAddress)
                      const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () async {
                        final v =
                            await askText(context, 'Edit address', _address);
                        if (v != null && v.isNotEmpty)
                          setState(() => _address = v);
                      },
                    ),
                  ]),
                ),
                const SizedBox(height: 6),
                const SizedBox(height: 10),
                PrimaryButton(
                  label: 'Save location',
                  onPressed: (_address.isEmpty || _loadingAddress)
                      ? null
                      : () async {
                    final selectedLocation = PlaceLocation(
                      address: _address,
                      city: _city,
                      latitude: _selectedPoint.latitude,
                      longitude: _selectedPoint.longitude,
                    );
                    ref.read(sessionProvider.notifier).update(
                          (u) => u.copyWith(
                            address: _address,
                            location: selectedLocation,
                            role: Role.bride,
                          ),
                        );
                    try {
                      await ref.read(sessionProvider.notifier).finishSignUp();
                    } catch (e) {
                      if (context.mounted) toast(context, 'Could not save your account: $e');
                      return;
                    }
                    if (!context.mounted) return;
                    Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const BrideShell()),
                        (_) => false);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}
