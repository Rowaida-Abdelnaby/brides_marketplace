import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'models.dart';
import 'state.dart';

/// Providers (photographers + makeup artists) used to draw map pins.
///
/// providersProvider already holds the live Firestore `providers` collection
/// (with lat / lng) when Firebase is connected, or the in-memory demo
/// providers otherwise.
final providerPinsProvider = StreamProvider<List<ProviderInfo>>((ref) {
  return Stream.value(ref.watch(providersProvider));
});
