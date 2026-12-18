import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import '../firebase_repo.dart';
import '../helpers.dart';
import '../main.dart' show firebaseReady;
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'provider_shell.dart';

class ProviderInfoScreen extends ConsumerStatefulWidget {
  const ProviderInfoScreen({super.key});
  @override
  ConsumerState<ProviderInfoScreen> createState() => _ProviderInfoState();
}

class _ProviderInfoState extends ConsumerState<ProviderInfoScreen> {
  final _form = GlobalKey<FormState>();
  final _years = TextEditingController();
  ServiceType? _service;
  String? _city;

  @override
  void dispose() {
    _years.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final img = await pickImageData(maxWidth: 320);
    if (img != null) ref.read(uploadsProvider.notifier).put('avatar', img);
  }

  void _open(String key, String title, String subtitle) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => UploadScreen(storeKey: key, title: title, subtitle: subtitle)));
    setState(() {});
  }

  bool _busy = false;

  Future<void> _finish() async {
    if (_busy) return;
    final ok = _form.currentState!.validate();
    final up = ref.read(uploadsProvider);
    if (!ok) return;
    final s = ref.read(sessionProvider);
    // With Firebase the provider document id is the Auth uid (see firestore.rules).
    final id = firebaseReady
        ? FirebaseRepo.uid!
        : 'u${DateTime.now().microsecondsSinceEpoch}';
    final info = ProviderInfo(
          id: id,
          name: s.name,
          service: _service!,
          city: _city!,
          address: _city!,
          years: int.tryParse(_years.text) ?? 0,
          rating: 0,
          ratingCount: 0,
          bio: '',
          packages: const [],
          phone: s.phone,
          avatarPath: up['avatar'],
          works: up['works'] != null ? [up['works']!] : const <String>[],
        );
    ref.read(sessionProvider.notifier).update((u) => u.copyWith(providerId: id, role: Role.provider, avatarPath: up['avatar']));
    setState(() => _busy = true);
    try {
      await ref.read(providersProvider.notifier).add(info);
      await ref.read(sessionProvider.notifier).finishSignUp();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toast(context, 'Could not save your account: $e');
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ref.read(uploadsProvider.notifier).clear();
    Navigator.push(context, MaterialPageRoute(builder: (_) => const SuccessScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final up = ref.watch(uploadsProvider);
    final name = ref.watch(sessionProvider).name;
    return Scaffold(
      appBar: backBar(title: 'Complete your details'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(children: [
                      Avatar(name: name, path: up['avatar'], size: 96, ring: true),
                      const Positioned(right: 0, bottom: 0, child: CircleAvatar(radius: 14, backgroundColor: C.navy, child: Icon(Icons.add_a_photo, size: 14, color: Colors.white))),
                    ]),
                  ),
                ),
                const SizedBox(height: 6),
                const Center(child: Text('Profile photo', style: TextStyle(fontSize: 12))),
                const SizedBox(height: 16),
                const Text('Specialty', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 6),
                DropdownButtonFormField<ServiceType>(
                  value: _service,
                  validator: (v) => v == null ? 'Choose your specialty' : null,
                  hint: const Text('Choose', style: TextStyle(color: C.grey, fontSize: 13)),
                  items: ServiceType.values.map((s) => DropdownMenuItem(value: s, child: Text(s.label))).toList(),
                  onChanged: (v) => setState(() => _service = v),
                  decoration: InputDecoration(
                    filled: true, fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),
                AppField(
                  label: 'Years of experience', hint: 'e.g. 5', controller: _years,
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                ),
                const Text('Work area', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _city,
                  validator: (v) => v == null ? 'Choose your area' : null,
                  hint: const Text('Choose city', style: TextStyle(color: C.grey, fontSize: 14)),
                  items: cities.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setState(() => _city = v),
                  decoration: InputDecoration(
                    filled: true, fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Previous work', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 6),
                _uploadRow('Upload photo', up.containsKey('works'), () => _open('works', 'Upload your previous work', 'Upload photos of your work to attract clients')),
                const SizedBox(height: 24),
                PrimaryButton(label: 'Finish', onPressed: _busy ? null : _finish),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _uploadRow(String label, bool done, VoidCallback onTap) => OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(done ? Icons.check_circle : Icons.upload, color: C.navy, size: 18),
        label: Text(done ? 'Uploaded' : label, style: const TextStyle(color: C.navy)),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: C.navy),
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
}

class UploadScreen extends ConsumerStatefulWidget {
  const UploadScreen({super.key, required this.storeKey, required this.title, required this.subtitle});
  final String storeKey, title, subtitle;
  @override
  ConsumerState<UploadScreen> createState() => _UploadState();
}

class _UploadState extends ConsumerState<UploadScreen> {
  String? _path;

  @override
  void initState() {
    super.initState();
    _path = ref.read(uploadsProvider)[widget.storeKey];
  }

  Future<void> _pick(ImageSource s) async {
    final img = await pickImageData(source: s);
    if (img != null) setState(() => _path = img);
  }

  @override
  Widget build(BuildContext context) {
    final done = _path != null;
    return Scaffold(
      appBar: backBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(widget.subtitle, style: const TextStyle(color: C.mauve)),
              const SizedBox(height: 24),
              DashedBox(
                child: done
                    ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const CircleAvatar(radius: 22, backgroundColor: Colors.white, child: Icon(Icons.check_circle, color: C.navy, size: 32)),
                        const SizedBox(height: 10),
                        const Text('Photo uploaded', style: TextStyle(fontWeight: FontWeight.w700)),
                      ])
                    : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        InkWell(
                          onTap: () => _pick(ImageSource.gallery),
                          child: const CircleAvatar(radius: 22, backgroundColor: Colors.white, child: Icon(Icons.upload_file, color: C.navy)),
                        ),
                        const SizedBox(height: 10),
                        const Text('Tap to choose a photo', style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        const Text('or', style: TextStyle(color: C.mauve)),
                        const SizedBox(height: 8),
                        PrimaryButton(label: 'Open camera', onPressed: () => _pick(ImageSource.camera), compact: true),
                      ]),
              ),
              if (done)
                Center(
                  child: TextButton.icon(
                    onPressed: () => setState(() => _path = null),
                    icon: const Icon(Icons.delete_outline, color: C.mauve),
                    label: const Text('Delete photo', style: TextStyle(color: C.mauve)),
                  ),
                ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Upload',
                onPressed: done
                    ? () {
                        ref.read(uploadsProvider.notifier).put(widget.storeKey, _path!);
                        Navigator.pop(context);
                      }
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SuccessScreen extends StatelessWidget {
  const SuccessScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Center(child: SvgPicture.asset('assets/images/success.svg', height: 190)),
              const SizedBox(height: 28),
              const Text('Well done!', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: C.mauve)),
              const SizedBox(height: 6),
              const Text('Your account is ready.', style: TextStyle(fontSize: 17)),
              const SizedBox(height: 6),
              const Text('Tap the button below to go to your home page.', style: TextStyle(color: C.mauve)),
              const SizedBox(height: 28),
              PrimaryButton(
                label: 'Go to home', icon: Icons.home_outlined,
                onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const ProviderShell()), (_) => false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
