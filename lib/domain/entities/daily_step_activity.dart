import 'package:step_tracer/domain/entities/step_data_error.dart';
import 'package:step_tracer/domain/entities/step_data_status.dart';

/// Pure-Dart domain entity representing one calendar day's step activity.
///
/// Missing, failed, and unavailable states always keep [steps] as `null` so they
/// can never be confused with a legitimate reading of `0` steps.
class DailyStepActivity {
  DailyStepActivity._({
    required DateTime reportingDate,
    required this.steps,
    required this.status,
    required this.isStale,
    required this.lastSuccessfulReadAt,
    required this.error,
  }) : reportingDate = normalizeDate(reportingDate) {
    if (steps != null && steps! < 0) {
      throw ArgumentError.value(
        steps,
        'steps',
        'Step count cannot be negative.',
      );
    }

    if (status.carriesStepCount) {
      if (steps == null) {
        throw ArgumentError.value(
          steps,
          'steps',
          'Status $status requires a non-null step count.',
        );
      }
      if (lastSuccessfulReadAt == null) {
        throw ArgumentError.value(
          lastSuccessfulReadAt,
          'lastSuccessfulReadAt',
          'Status $status requires a lastSuccessfulReadAt timestamp.',
        );
      }
    } else if (steps != null) {
      throw ArgumentError.value(
        steps,
        'steps',
        'Status $status must keep steps as null.',
      );
    }

    if (status == StepDataStatus.stale && !isStale) {
      throw ArgumentError.value(
        isStale,
        'isStale',
        'Status StepDataStatus.stale requires isStale to be true.',
      );
    }
  }

  /// Creates an up-to-date, trustworthy step reading (including 0 steps).
  factory DailyStepActivity.available({
    required DateTime reportingDate,
    required int steps,
    required DateTime readAt,
  }) {
    return DailyStepActivity._(
      reportingDate: reportingDate,
      steps: steps,
      status: StepDataStatus.available,
      isStale: false,
      lastSuccessfulReadAt: readAt,
      error: null,
    );
  }

  /// Creates a reading that covers only part of the reporting day.
  factory DailyStepActivity.partial({
    required DateTime reportingDate,
    required int steps,
    required DateTime readAt,
  }) {
    return DailyStepActivity._(
      reportingDate: reportingDate,
      steps: steps,
      status: StepDataStatus.partial,
      isStale: false,
      lastSuccessfulReadAt: readAt,
      error: null,
    );
  }

  /// Preserves a prior trustworthy step count while explicitly marking it stale.
  factory DailyStepActivity.stale({
    required DateTime reportingDate,
    required int steps,
    required DateTime lastSuccessfulReadAt,
    StepDataError? error,
  }) {
    return DailyStepActivity._(
      reportingDate: reportingDate,
      steps: steps,
      status: StepDataStatus.stale,
      isStale: true,
      lastSuccessfulReadAt: lastSuccessfulReadAt,
      error: error,
    );
  }

  /// Represents absent data for [reportingDate]. [steps] is always `null`.
  factory DailyStepActivity.missing({
    required DateTime reportingDate,
    DateTime? checkedAt,
  }) {
    return DailyStepActivity._(
      reportingDate: reportingDate,
      steps: null,
      status: StepDataStatus.missing,
      isStale: false,
      lastSuccessfulReadAt: checkedAt,
      error: null,
    );
  }

  /// Represents a failed refresh with no prior trustworthy step count.
  factory DailyStepActivity.failed({
    required DateTime reportingDate,
    required StepDataError error,
  }) {
    return DailyStepActivity._(
      reportingDate: reportingDate,
      steps: null,
      status: StepDataStatus.failed,
      isStale: false,
      lastSuccessfulReadAt: null,
      error: error,
    );
  }

  /// Represents an unavailable data source with no prior trustworthy step count.
  factory DailyStepActivity.unavailable({
    required DateTime reportingDate,
    StepDataError? error,
  }) {
    return DailyStepActivity._(
      reportingDate: reportingDate,
      steps: null,
      status: StepDataStatus.unavailable,
      isStale: false,
      lastSuccessfulReadAt: null,
      error: error,
    );
  }

  /// Normalizes any [DateTime] to its calendar date (year, month, day).
  static DateTime normalizeDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Calendar day this record describes (normalized to local midnight).
  final DateTime reportingDate;

  /// Step count when available, partial, or retained as stale; `null` when
  /// missing, failed, or unavailable.
  final int? steps;

  /// Explicit availability/quality state.
  final StepDataStatus status;

  /// Whether a retained reading is stale due to age or a failed refresh.
  final bool isStale;

  /// Timestamp of the last successful read (or last successful empty check).
  final DateTime? lastSuccessfulReadAt;

  /// Optional failure details when a refresh failed or the source is unavailable.
  final StepDataError? error;

  /// True when a non-null step reading (including `0`) is present.
  bool get hasStepCount => steps != null;

  /// True only when [status] is [StepDataStatus.missing].
  bool get isMissing => status == StepDataStatus.missing;

  /// True when a prior trustworthy value is preserved even if marked stale.
  bool get hasTrustworthyValue => status.carriesStepCount && steps != null;

  /// True when optional failure metadata is attached.
  bool get hasError => error != null;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is DailyStepActivity &&
            other.reportingDate == reportingDate &&
            other.steps == steps &&
            other.status == status &&
            other.isStale == isStale &&
            other.lastSuccessfulReadAt == lastSuccessfulReadAt &&
            other.error == error);
  }

  @override
  int get hashCode => Object.hash(
    reportingDate,
    steps,
    status,
    isStale,
    lastSuccessfulReadAt,
    error,
  );

  @override
  String toString() {
    return 'DailyStepActivity('
        'reportingDate: $reportingDate, '
        'steps: $steps, '
        'status: $status, '
        'isStale: $isStale, '
        'lastSuccessfulReadAt: $lastSuccessfulReadAt, '
        'error: $error'
        ')';
  }
}
