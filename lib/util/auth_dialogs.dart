import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/errors/app_exception.dart';
import '../providers/app_providers.dart';
import '../routing/route_names.dart';

Future<void> confirmAndSignOut(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text(
        'Sign Out?',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: const Text(
        'Are you sure you want to sign out of your MARKETFind account?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Sign Out'),
        ),
      ],
    ),
  );

  if (confirmed != true) return;

  try {
    await ref.read(supabaseClientProvider).auth.signOut();
    ref.read(prototypeSessionProfileProvider.notifier).state = null;
    ref.invalidate(currentProfileProvider);

    if (!context.mounted) return;
    context.go(RouteNames.login);
  } catch (e) {
    if (!context.mounted) return;
    final message = AppException.fromError(e).toString();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
