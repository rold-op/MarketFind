import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/errors/app_exception.dart';
import '../core/theme/app_colors.dart';
import '../l10n/app_strings.dart';
import '../l10n/locale_controller.dart';
import '../providers/app_providers.dart';
import '../routing/route_names.dart';
import '../widgets/app_snack_bar.dart';

Future<void> confirmAndSignOut(BuildContext context, WidgetRef ref) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  final strings = ref.read(appStringsProvider);

  final confirmed = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss sign out dialog',
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.64 : 0.44),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200),
    pageBuilder: (ctx, _, __) => _SignOutConfirmDialog(strings: strings),
    transitionBuilder: (ctx, animation, _, child) {
      if (reduceMotion) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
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
    final message = AppException.fromError(e).userMessage;
    AppSnackBar.error(context, message);
  }
}

class _SignOutConfirmDialog extends StatelessWidget {
  final AppStrings strings;

  const _SignOutConfirmDialog({required this.strings});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor =
        isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final titleColor =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final bodyColor =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final confirmBg =
        isDark ? const Color(0xFFA82443) : AppColors.primaryMaroon;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Material(
            color: surfaceColor,
            elevation: 0,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    strings.get('sign_out_title'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: titleColor,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.get('sign_out_prompt'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 14,
                          height: 1.45,
                          color: bodyColor,
                        ),
                  ),
                  const SizedBox(height: 24),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stackActions = constraints.maxWidth < 240;

                      final cancelBtn = _DialogActionButton(
                        label: strings.cancel,
                        backgroundColor: Colors.transparent,
                        foregroundColor: AppColors.primaryMaroon,
                        onTap: () => Navigator.of(context).pop(false),
                      );
                      final confirmBtn = _DialogActionButton(
                        label: strings.get('sign_out'),
                        backgroundColor: confirmBg,
                        foregroundColor: AppColors.pureWhite,
                        onTap: () => Navigator.of(context).pop(true),
                      );

                      if (stackActions) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            confirmBtn,
                            const SizedBox(height: 10),
                            cancelBtn,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: cancelBtn),
                          const SizedBox(width: 10),
                          Expanded(child: confirmBtn),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogActionButton extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  const _DialogActionButton({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: foregroundColor,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ),
    );
  }
}
