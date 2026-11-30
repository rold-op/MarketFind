import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shimmer/shimmer.dart';
import '../core/responsive/responsive_layout.dart';
import '../core/theme/app_colors.dart';

/// 1. EMPTY STATE: Guides user before data exists
class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final info = ResponsiveInfo.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(info.isUltraCompact ? 16 : 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: info.isUltraCompact ? 56 : 72,
                height: info.isUltraCompact ? 56 : 72,
                decoration: const BoxDecoration(
                  color: AppColors.lightPinkBlush,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: info.isUltraCompact ? 28 : 34,
                  color: AppColors.primaryMaroon,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (action != null) ...[
                const SizedBox(height: 18),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 2 & 5. LOADING STATE + SLOW NETWORK INDICATOR:
/// Perceived speed via skeleton shimmer + incremental slow-network progress
class LoadingStateView extends StatefulWidget {
  final String message;
  final bool showSkeletonGrid;

  const LoadingStateView({
    super.key,
    this.message = 'Loading MARKETFind...',
    this.showSkeletonGrid = false,
  });

  @override
  State<LoadingStateView> createState() => _LoadingStateViewState();
}

class _LoadingStateViewState extends State<LoadingStateView> {
  bool _isSlowNetwork = false;
  Timer? _slowNetworkTimer;

  @override
  void initState() {
    super.initState();
    _slowNetworkTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _isSlowNetwork = true);
      }
    });
  }

  @override
  void dispose() {
    _slowNetworkTimer?.cancel();
    _slowNetworkTimer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_isSlowNetwork)
          Container(
            margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.lightPinkBlush,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.network_check_rounded,
                      size: 16,
                      color: AppColors.primaryMaroon,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Connection is slower than usual — still fetching live Marawi store data...',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.darkNavy,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: const LinearProgressIndicator(
                    minHeight: 4,
                    color: AppColors.primaryMaroon,
                    backgroundColor: AppColors.pureWhite,
                  ),
                ),
              ],
            ),
          ),
        if (widget.showSkeletonGrid)
          LayoutBuilder(
            builder: (context, constraints) {
              final info = ResponsiveInfo.fromConstraints(constraints, context);
              final cols = info.gridColumnsForWidth(constraints.maxWidth);
              return Shimmer.fromColors(
                baseColor: AppColors.lightGrey,
                highlightColor: AppColors.pureWhite,
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: info.horizontalPadding,
                  ),
                  itemCount: cols * 2,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: info.gridSpacing,
                    crossAxisSpacing: info.gridSpacing,
                    childAspectRatio: cols == 1 ? 1.45 : 0.74,
                  ),
                  itemBuilder: (_, __) => Container(
                    decoration: BoxDecoration(
                      color: AppColors.lightGrey,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              );
            },
          )
        else
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: AppColors.primaryMaroon),
                const SizedBox(height: 14),
                Text(
                  widget.message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// 3. ERROR STATE: Clear cause plus actionable recovery
class ErrorStateView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ErrorStateView({
    super.key,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return EmptyStateView(
      icon: Icons.error_outline_rounded,
      title: 'Unable to Load Data',
      subtitle: message,
      action: onRetry != null
          ? ElevatedButton.icon(
              onPressed: onRetry,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(180, 44),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try Again'),
            )
          : null,
    );
  }
}

/// 4. OFFLINE STATE BANNER: Inform state & prevent blank views
class OfflineBanner extends StatelessWidget {
  final VoidCallback? onRetry;
  const OfflineBanner({super.key, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: AppColors.darkNavy,
      child: Row(
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            color: AppColors.lightPinkBlush,
            size: 18,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'You are offline. Showing last cached data where available.',
              style: TextStyle(
                color: AppColors.pureWhite,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text(
                'Retry',
                style: TextStyle(
                  color: AppColors.lightPinkBlush,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 6. ZERO SEARCH RESULTS STATE: Suggestions & alternatives, no dead ends
class ZeroSearchResultsView extends StatelessWidget {
  final String query;
  final List<String> suggestedKeywords;
  final ValueChanged<String> onSelectSuggestion;
  final VoidCallback onResetFilters;

  const ZeroSearchResultsView({
    super.key,
    required this.query,
    required this.suggestedKeywords,
    required this.onSelectSuggestion,
    required this.onResetFilters,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedQuery = query.trim();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.lightPinkBlush,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off_rounded,
              size: 34,
              color: AppColors.primaryMaroon,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            trimmedQuery.isEmpty
                ? 'No products match these filters'
                : 'No results for "$trimmedQuery"',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Check spelling, clear price/stock filters, or try popular searches around MSU & Marawi:',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (suggestedKeywords.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: suggestedKeywords.map((kw) {
                return ActionChip(
                  label: Text(kw),
                  backgroundColor: AppColors.lightPinkBlush,
                  labelStyle: const TextStyle(
                    color: AppColors.darkNavy,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  shape: const StadiumBorder(),
                  onPressed: () => onSelectSuggestion(kw),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: onResetFilters,
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: const Text('Reset All Filters'),
          ),
        ],
      ),
    );
  }
}

/// 7. PERMISSION DENIED STATE: Explain rationale and recovery route
class PermissionDeniedView extends StatelessWidget {
  final String permissionName;
  final String rationale;
  final VoidCallback onUseManualFallback;

  const PermissionDeniedView({
    super.key,
    required this.permissionName,
    required this.rationale,
    required this.onUseManualFallback,
  });

  Future<void> _openSettingsSafely(BuildContext context) async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open device settings automatically.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.lightGrey, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.lightPinkBlush,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.location_off_rounded,
              color: AppColors.primaryMaroon,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '$permissionName Permission Needed',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            rationale,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => _openSettingsSafely(context),
            icon: const Icon(Icons.settings_outlined, size: 18),
            label: const Text('Open Device Settings'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onUseManualFallback,
            child: const Text('Use MSU Main Campus Landmark Instead'),
          ),
        ],
      ),
    );
  }
}

/// 8. SESSION EXPIRY BANNER: Persists draft notice before re-auth
class SessionExpiredBanner extends StatelessWidget {
  final bool hasSavedDraft;
  final VoidCallback onSignInAgain;

  const SessionExpiredBanner({
    super.key,
    this.hasSavedDraft = false,
    required this.onSignInAgain,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightPinkBlush,
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: AppColors.primaryMaroon.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lock_clock_rounded,
                color: AppColors.primaryMaroon,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your session has expired',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hasSavedDraft
                ? 'Your unsaved form inputs have been preserved locally. Sign in again to continue right where you left off.'
                : 'Please sign in again to continue using MARKETFind.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.darkNavy,
                ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: onSignInAgain,
            child: const Text('Sign In Again'),
          ),
        ],
      ),
    );
  }
}

/// 10. SUCCESS STATE CARD: Acknowledge completion + clear next step
class SuccessStateCard extends StatelessWidget {
  final String title;
  final String message;
  final String nextStepLabel;
  final VoidCallback onNextStep;

  const SuccessStateCard({
    super.key,
    required this.title,
    required this.message,
    required this.nextStepLabel,
    required this.onNextStep,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.lightGrey, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.lightPinkBlush,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: AppColors.primaryMaroon,
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.mutedSlate,
                ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: onNextStep,
            child: Text(nextStepLabel),
          ),
        ],
      ),
    );
  }
}
