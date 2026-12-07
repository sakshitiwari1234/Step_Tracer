import 'package:step_tracer/domain/entities/daily_step_activity.dart';
import 'package:step_tracer/domain/entities/step_data_error.dart';

/// Pure domain rules governing step activity data quality and freshness.
///
/// These rules enforce local-first data honesty without inferring causes for
/// activity changes:
/// - Missing data (`steps == null`) stays distinct from a `0` step count.
/// - Failed refreshes preserve any prior trustworthy value as `stale`.
class StepActivityQualityRules {
  const StepActivityQualityRules();

  /// Resolves a completed read from a step source into a [DailyStepActivity].
  DailyStepActivity resolveSuccessfulRead({
    required DateTime reportingDate,
    required int? steps,
    required DateTime readAt,
    bool isPartial = false,
  }) {
    if (steps == null) {
      return DailyStepActivity.missing(
        reportingDate: reportingDate,
        checkedAt: readAt,
      );
    }

    if (isPartial) {
      return DailyStepActivity.partial(
        reportingDate: reportingDate,
        steps: steps,
        readAt: readAt,
      );
    }

    return DailyStepActivity.available(
      reportingDate: reportingDate,
      steps: steps,
      readAt: readAt,
    );
  }

  /// Resolves a failed refresh while preserving any prior trustworthy reading
  /// for the same [reportingDate] as stale.
  DailyStepActivity resolveFailedRefresh({
    required DateTime reportingDate,
    required StepDataError error,
    DailyStepActivity? previous,
  }) {
    final normalizedDate = DailyStepActivity.normalizeDate(reportingDate);

    if (previous != null &&
        previous.reportingDate == normalizedDate &&
        previous.hasTrustworthyValue) {
      return DailyStepActivity.stale(
        reportingDate: previous.reportingDate,
        steps: previous.steps!,
        lastSuccessfulReadAt: previous.lastSuccessfulReadAt!,
        error: error,
      );
    }

    if (error.type == StepDataErrorType.sourceUnavailable ||
        error.type == StepDataErrorType.permissionDenied) {
      return DailyStepActivity.unavailable(
        reportingDate: normalizedDate,
        error: error,
      );
    }

    return DailyStepActivity.failed(
      reportingDate: normalizedDate,
      error: error,
    );
  }

  /// Marks a trustworthy reading as stale when its age exceeds [maxAge].
  DailyStepActivity applyFreshness({
    required DailyStepActivity activity,
    required DateTime now,
    required Duration maxAge,
  }) {
    if (!activity.hasTrustworthyValue || activity.isStale) {
      return activity;
    }

    final lastRead = activity.lastSuccessfulReadAt!;
    if (now.difference(lastRead) > maxAge) {
      return DailyStepActivity.stale(
        reportingDate: activity.reportingDate,
        steps: activity.steps!,
        lastSuccessfulReadAt: lastRead,
        error: activity.error,
      );
    }

    return activity;
  }
}

