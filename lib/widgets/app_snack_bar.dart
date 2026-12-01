import 'package:material_ui/material_ui.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import 'app_icon.dart';

enum AppSnackBarType {
  success,
  error,
  warning,
  info,
}

/// MARKETFind-themed floating feedback toast for form submissions and actions.
class AppSnackBar {
  AppSnackBar._();

  static void show(
    BuildContext context, {
    required String message,
    AppSnackBarType type = AppSnackBarType.info,
    String? title,
    Duration? duration,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveDuration = duration ??
        (type == AppSnackBarType.error
            ? const Duration(seconds: 4)
            : const Duration(seconds: 3));

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          padding: EdgeInsets.zero,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          dismissDirection: DismissDirection.horizontal,
          duration: effectiveDuration,
          content: _AppSnackBarBody(
            title: title,
            message: message,
            type: type,
            isDark: isDark,
            onDismiss: () => messenger.hideCurrentSnackBar(),
          ),
        ),
      );
  }

  static void success(
    BuildContext context,
    String message, {
    String? title,
    Duration? duration,
  }) {
    show(
      context,
      message: message,
      title: title,
      type: AppSnackBarType.success,
      duration: duration,
    );
  }

  static void error(
    BuildContext context,
    String message, {
    String? title,
    Duration? duration,
  }) {
    show(
      context,
      message: message,
      title: title,
      type: AppSnackBarType.error,
      duration: duration,
    );
  }

  static void warning(
    BuildContext context,
    String message, {
    String? title,
    Duration? duration,
  }) {
    show(
      context,
      message: message,
      title: title,
      type: AppSnackBarType.warning,
      duration: duration,
    );
  }

  static void info(
    BuildContext context,
    String message, {
    String? title,
    Duration? duration,
  }) {
    show(
      context,
      message: message,
      title: title,
      type: AppSnackBarType.info,
      duration: duration,
    );
  }
}

class _AppSnackBarBody extends StatelessWidget {
  final String? title;
  final String message;
  final AppSnackBarType type;
  final bool isDark;
  final VoidCallback onDismiss;

  const _AppSnackBarBody({
    this.title,
    required this.message,
    required this.type,
    required this.isDark,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final Color surfaceColor;
    final Color? borderColor;
    final Color badgeBg;
    final Color badgeFg;
    final AppIconGlyph iconGlyph;

    switch (type) {
      case AppSnackBarType.success:
        surfaceColor =
            isDark ? const Color(0xFF26232D) : AppColors.inkBlack;
        borderColor = isDark ? const Color(0xFF3B3547) : null;
        badgeBg = isDark ? const Color(0xFFA82443) : AppColors.primaryMaroon;
        badgeFg = AppColors.pureWhite;
        iconGlyph = AppIconGlyph.checkCircleSolid;
        break;
      case AppSnackBarType.error:
        surfaceColor =
            isDark ? const Color(0xFF2D171E) : const Color(0xFF2A1219);
        borderColor = isDark ? const Color(0xFF5A2533) : null;
        badgeBg = const Color(0xFFFB7185).withValues(alpha: 0.22);
        badgeFg = const Color(0xFFFB7185);
        iconGlyph = AppIconGlyph.warning;
        break;
      case AppSnackBarType.warning:
        surfaceColor =
            isDark ? const Color(0xFF26232D) : AppColors.inkBlack;
        borderColor = isDark ? const Color(0xFF3B3547) : null;
        badgeBg = const Color(0xFFF59E0B).withValues(alpha: 0.20);
        badgeFg = const Color(0xFFFBBF24);
        iconGlyph = AppIconGlyph.warning;
        break;
      case AppSnackBarType.info:
        surfaceColor =
            isDark ? const Color(0xFF26232D) : AppColors.inkBlack;
        borderColor = isDark ? const Color(0xFF3B3547) : null;
        badgeBg = AppColors.lightPinkBlush.withValues(alpha: 0.18);
        badgeFg = AppColors.lightPinkBlush;
        iconGlyph = AppIconGlyph.checkCircle;
        break;
    }

    final textColor =
        isDark ? const Color(0xFFF4F1F6) : AppColors.pureWhite;
    final mutedTextColor = textColor.withValues(alpha: 0.72);
    final closeColor = textColor.withValues(alpha: 0.58);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: borderColor != null
                ? Border.all(color: borderColor, width: 1)
                : null,
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: AppColors.inkBlack.withValues(alpha: 0.18),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: AppIcon(
                  iconGlyph,
                  size: 19,
                  color: badgeFg,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: title != null && title!.trim().isNotEmpty
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.15,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            message,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              height: 1.32,
                              color: mutedTextColor,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        message,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          letterSpacing: -0.15,
                          color: textColor,
                        ),
                      ),
              ),
              const SizedBox(width: 6),
              Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onDismiss,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: AppIcon(
                      AppIconGlyph.close,
                      size: 16,
                      color: closeColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
