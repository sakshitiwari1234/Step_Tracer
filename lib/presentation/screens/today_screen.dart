import 'package:flutter/material.dart';
import 'package:step_tracer/domain/entities/daily_step_activity.dart';
import 'package:step_tracer/domain/entities/step_data_error.dart';
import 'package:step_tracer/domain/entities/step_data_status.dart';
import 'package:step_tracer/presentation/viewmodels/today_viewmodel.dart';
import 'package:step_tracer/services/health_connect/health_connect_client.dart';

/// Today destination displaying Health Connect permission state and Today's
/// [DailyStepActivity].
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, required this.viewModel});

  final TodayViewModel viewModel;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted &&
          widget.viewModel.activity == null &&
          !widget.viewModel.isLoading) {
        widget.viewModel.load();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final activity = vm.activity;
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;

        return RefreshIndicator(
          onRefresh: vm.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _TodayHeaderCard(
                reportingDate: vm.reportingDate,
                isBusy: vm.isLoading || vm.isRequestingPermission,
                onRefresh: vm.refresh,
              ),
              const SizedBox(height: 16),
              if (activity == null && vm.isLoading)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          'Checking Health Connect...',
                          style: theme.textTheme.bodyLarge,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else if (activity != null && activity.hasTrustworthyValue)
                _TrustworthyStepsCard(
                  activity: activity,
                  availability: vm.availability,
                  isBusy: vm.isLoading || vm.isRequestingPermission,
                  onRequestPermission: vm.requestPermission,
                  onInstallHealthConnect: vm.installHealthConnect,
                  onRetry: vm.refresh,
                )
              else if (vm.availability ==
                  HealthConnectAvailabilityStatus.needsUpdateOrInstall)
                _ActionStateCard(
                  icon: Icons.system_update_outlined,
                  iconColor: colorScheme.primary,
                  title: 'Install or update Health Connect',
                  description: 'Step Tracer reads your daily step totals from Health Connect. Install or update Health Connect to continue.',
                  primaryLabel: 'Install Health Connect',
                  onPrimaryPressed: vm.isLoading
                      ? null
                      : vm.installHealthConnect,
                  secondaryLabel: 'Recheck',
                  onSecondaryPressed: vm.isLoading ? null : vm.refresh,
                )
              else if (vm.availability ==
                  HealthConnectAvailabilityStatus.unavailable)
                _ActionStateCard(
                  icon: Icons.health_and_safety_outlined,
                  iconColor: colorScheme.onSurfaceVariant,
                  title: 'Health Connect is unavailable',
                  description: 'Health Connect is not available on this device or profile (for example, Android versions earlier than 9 or restricted profiles).',
                  primaryLabel: 'Recheck',
                  onPrimaryPressed: vm.isLoading ? null : vm.refresh,
                )
              else if (vm.needsPermissionRationale)
                _ActionStateCard(
                  icon: Icons.directions_walk_outlined,
                  iconColor: colorScheme.primary,
                  title: vm.hasAttemptedPermissionRequest
                      ? 'Step permission not granted'
                      : 'Connect Health Connect',
                  description: vm.hasAttemptedPermissionRequest
                      ? 'Step Tracer needs read-only step count access in Health Connect to show today\'s steps. No location, microphone, or cloud tracking is used.'
                      : 'Step Tracer requests read-only step count permission from Health Connect so your daily walking summary stays local on your device.',
                  primaryLabel: vm.isRequestingPermission
                      ? 'Requesting access...'
                      : 'Grant step access',
                  onPrimaryPressed: (vm.isRequestingPermission || vm.isLoading)
                      ? null
                      : vm.requestPermission,
                )
              else if (activity != null &&
                  activity.status == StepDataStatus.missing)
                _ActionStateCard(
                  icon: Icons.hourglass_empty_outlined,
                  iconColor: colorScheme.onSurfaceVariant,
                  title: 'No step data yet',
                  description: 'Health Connect has no step records for today yet. Missing data is never shown as 0.',
                  footnote: activity.lastSuccessfulReadAt != null
                      ? 'Last checked at ${_formatTime(activity.lastSuccessfulReadAt!)}'
                      : null,
                  primaryLabel: 'Refresh',
                  onPrimaryPressed: vm.isLoading ? null : vm.refresh,
                )
              else
                _ActionStateCard(
                  icon: Icons.error_outline,
                  iconColor: colorScheme.error,
                  title: 'Could not read today\'s steps',
                  description:
                      activity?.error?.message ??
                      'Unable to read step data from Health Connect.',
                  primaryLabel: 'Retry',
                  onPrimaryPressed: vm.isLoading ? null : vm.refresh,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TodayHeaderCard extends StatelessWidget {
  const _TodayHeaderCard({
    required this.reportingDate,
    required this.isBusy,
    required this.onRefresh,
  });

  final DateTime reportingDate;
  final bool isBusy;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _formatDate(reportingDate),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Source: Health Connect (local)',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: isBusy ? null : onRefresh,
              tooltip: 'Refresh today\'s steps',
              icon: isBusy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrustworthyStepsCard extends StatelessWidget {
  const _TrustworthyStepsCard({
    required this.activity,
    required this.availability,
    required this.isBusy,
    required this.onRequestPermission,
    required this.onInstallHealthConnect,
    required this.onRetry,
  });

  final DailyStepActivity activity;
  final HealthConnectAvailabilityStatus? availability;
  final bool isBusy;
  final VoidCallback onRequestPermission;
  final VoidCallback onInstallHealthConnect;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final steps = activity.steps!;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: '$steps ${steps == 1 ? 'step' : 'steps'} today',
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    _formatSteps(steps),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    steps == 1 ? 'step' : 'steps',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (activity.lastSuccessfulReadAt != null) ...[
              const SizedBox(height: 8),
              Text(
                'Last read at ${_formatTime(activity.lastSuccessfulReadAt!)}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (activity.status == StepDataStatus.partial) ...[
              const SizedBox(height: 12),
              Chip(
                label: const Text('Partial day data'),
                avatar: Icon(
                  Icons.timelapse_outlined,
                  size: 18,
                  color: colorScheme.onSecondaryContainer,
                ),
              ),
            ],
            if (activity.isStale) ...[
              const SizedBox(height: 16),
              _StaleNoticeBanner(
                error: activity.error,
                availability: availability,
                isBusy: isBusy,
                onRequestPermission: onRequestPermission,
                onInstallHealthConnect: onInstallHealthConnect,
                onRetry: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StaleNoticeBanner extends StatelessWidget {
  const _StaleNoticeBanner({
    required this.error,
    required this.availability,
    required this.isBusy,
    required this.onRequestPermission,
    required this.onInstallHealthConnect,
    required this.onRetry,
  });

  final StepDataError? error;
  final HealthConnectAvailabilityStatus? availability;
  final bool isBusy;
  final VoidCallback onRequestPermission;
  final VoidCallback onInstallHealthConnect;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final String reason = switch (error?.type) {
      StepDataErrorType.permissionDenied => 'Step permission is currently denied or revoked. Showing last trustworthy reading.',
      StepDataErrorType.sourceUnavailable =>
        availability == HealthConnectAvailabilityStatus.needsUpdateOrInstall
            ? 'Health Connect needs an install or update. Showing last trustworthy reading.'
            : 'Health Connect is currently unavailable. Showing last trustworthy reading.',
      StepDataErrorType.readFailed || StepDataErrorType.unknown =>
        'Latest refresh failed (${error?.message ?? 'unknown error'}). Showing last trustworthy reading.',
      null => 'Showing last trustworthy reading; data may be out of date.',
    };

    final (String actionLabel, VoidCallback action) = switch (error?.type) {
      StepDataErrorType.permissionDenied => (
        'Grant step access',
        onRequestPermission,
      ),
      StepDataErrorType.sourceUnavailable
          when availability ==
              HealthConnectAvailabilityStatus.needsUpdateOrInstall =>
        ('Install Health Connect', onInstallHealthConnect),
      _ => ('Retry refresh', onRetry),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline,
                size: 18,
                color: colorScheme.onSecondaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Stale data',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            reason,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: isBusy ? null : action,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _ActionStateCard extends StatelessWidget {
  const _ActionStateCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.primaryLabel,
    required this.onPrimaryPressed,
    this.secondaryLabel,
    this.onSecondaryPressed,
    this.footnote,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final String primaryLabel;
  final VoidCallback? onPrimaryPressed;
  final String? secondaryLabel;
  final VoidCallback? onSecondaryPressed;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Icon(icon, size: 36, color: iconColor)),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              description,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (footnote != null) ...[
              const SizedBox(height: 8),
              Text(
                footnote!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: onPrimaryPressed,
                  child: Text(primaryLabel),
                ),
                if (secondaryLabel != null)
                  OutlinedButton(
                    onPressed: onSecondaryPressed,
                    child: Text(secondaryLabel!),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const List<String> _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _formatDate(DateTime date) {
  final month = _monthNames[date.month - 1];
  return 'Today · $month ${date.day}, ${date.year}';
}

String _formatTime(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String _formatSteps(int steps) {
  final digits = steps.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    if (i > 0 && remaining % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
