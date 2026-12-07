import 'package:step_tracer/domain/entities/daily_step_activity.dart';

/// Domain contract for reading and refreshing daily step activity.
///
/// Implementations are responsible for honoring data-quality invariants:
/// missing readings must remain distinct from `0`, and failed refreshes must
/// preserve prior trustworthy readings as stale.
abstract interface class StepActivityRepository {
  /// Returns the current known [DailyStepActivity] for [reportingDate].
  Future<DailyStepActivity> getDailyActivity(DateTime reportingDate);

  /// Attempts to refresh [DailyStepActivity] for [reportingDate] from the
  /// underlying data source, preserving prior trustworthy data if it fails.
  Future<DailyStepActivity> refreshDailyActivity(DateTime reportingDate);
}

