/// Explicit quality and availability state for a day's step activity.
enum StepDataStatus {
  /// Step count is present and considered current (including a valid 0 count).
  available,

  /// Step count is present, but reflects incomplete coverage for the day.
  partial,

  /// A previous trustworthy step count is preserved while marked stale.
  stale,

  /// No step activity data was found for the reporting date.
  missing,

  /// A refresh attempt failed and no prior trustworthy step count exists.
  failed,

  /// The step data source is unavailable (for example, missing or unpermitted)
  /// and no prior trustworthy step count exists.
  unavailable,
}

extension StepDataStatusX on StepDataStatus {
  /// Whether this status carries a trustworthy (possibly stale) step reading.
  bool get carriesStepCount => switch (this) {
    StepDataStatus.available ||
    StepDataStatus.partial ||
    StepDataStatus.stale => true,
    StepDataStatus.missing ||
    StepDataStatus.failed ||
    StepDataStatus.unavailable => false,
  };
}

