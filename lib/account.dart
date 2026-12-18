import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_repo.dart';
import 'helpers.dart';
import 'main.dart' show firebaseReady;
import 'models.dart';
import 'screens/auth.dart';
import 'state.dart';
import 'theme.dart';

/// "Log out" and "Delete account" at the bottom of both profile screens.
class AccountActions extends ConsumerStatefulWidget {
  const AccountActions({super.key});
  @override
  ConsumerState<AccountActions> createState() => _AccountActionsState();
}

class _AccountActionsState extends ConsumerState<AccountActions> {
  bool _busy = false;

  void _toLogin() {
    ref.read(sessionProvider.notifier).reset(); // also signs out of Firebase
    ref.read(uploadsProvider.notifier).clear();
    ref.read(tabProvider.notifier).set(0);
    ref.read(providerTabProvider.notifier).set(0);
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  Future<void> _logOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Stay')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Log out')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await saveRemember(false);
    if (mounted) _toLogin();
  }

  Future<void> _delete() async {
    final isProvider = ref.read(sessionProvider).role == Role.provider;
    final google = firebaseReady && FirebaseRepo.usesGoogle;
    final pass = TextEditingController();
    final confirm = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Delete your account?'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                isProvider
                    ? 'Your page, packages, photos, calendar and ratings will be deleted. '
                        'Your bookings will be cancelled and brides will see that. This cannot be undone.'
                    : 'Your profile and photo will be deleted and your bookings will be cancelled. '
                        'This cannot be undone.',
                style: const TextStyle(color: C.mauve),
              ),
              const SizedBox(height: 14),
              if (firebaseReady && !google) ...[
                TextField(
                  controller: pass,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Your password'),
                  onChanged: (_) => setS(() {}),
                ),
                const SizedBox(height: 8),
              ],
              if (google)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('You will be asked to choose your Google account again.',
                      style: TextStyle(fontSize: 13)),
                ),
              TextField(
                controller: confirm,
                decoration: const InputDecoration(labelText: 'Type DELETE to confirm'),
                onChanged: (_) => setS(() {}),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            Builder(builder: (_) {
              final ready = confirm.text.trim().toUpperCase() == 'DELETE' &&
                  (!firebaseReady || google || pass.text.isNotEmpty);
              return TextButton(
                onPressed: ready ? () => Navigator.pop(ctx, true) : null,
                child: Text('Delete',
                    style: TextStyle(color: ready ? Colors.red : C.grey, fontWeight: FontWeight.w700)),
              );
            }),
          ],
        ),
      ),
    );
    final password = pass.text;
    pass.dispose();
    confirm.dispose();
    if (go != true || !mounted) return;

    setState(() => _busy = true);
    String? err;
    if (firebaseReady) {
      // 1. prove it is really the owner (Firebase requires a recent log in)
      err = await FirebaseRepo.reauthenticate(google ? null : password);
      if (err == null) {
        // 2. cancel / decline the open bookings so the other side knows
        final bookings = ref.read(bookingsProvider.notifier);
        final mine = isProvider ? ref.read(ownerBookingsProvider) : ref.read(myBookingsProvider);
        for (final b in mine) {
          if (b.status == BookingStatus.pending) {
            await bookings.setStatus(b.id, isProvider ? BookingStatus.rejected : BookingStatus.cancelled);
          } else if (b.status == BookingStatus.confirmed) {
            await bookings.setStatus(b.id, BookingStatus.cancelled);
          }
        }
        // 3. delete the data and the login
        try {
          await FirebaseRepo.deleteAccountData(isProvider: isProvider);
        } catch (e) {
          err = 'Could not delete the account: $e';
        }
      }
    } else {
      ref.read(accountsProvider.notifier).remove(ref.read(sessionProvider).email);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      toast(context, err);
      return;
    }
    await saveRemember(false);
    if (!mounted) return;
    toast(context, 'Your account was deleted.');
    _toLogin();
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _busy ? null : _logOut,
        icon: const Icon(Icons.logout, color: C.navy),
        label: const Text('Log out', style: TextStyle(color: C.navy, fontWeight: FontWeight.w600)),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: C.navy),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      const SizedBox(height: 6),
      TextButton.icon(
        onPressed: _busy ? null : _delete,
        icon: _busy
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.delete_forever_outlined, color: Colors.red),
        label: Text(_busy ? 'Deleting…' : 'Delete account', style: const TextStyle(color: Colors.red)),
      ),
    ]);
  }
}
