import 'package:step_tracer/data/datasources/health_connect_step_datasource.dart';
import 'package:step_tracer/domain/entities/daily_step_activity.dart';
import 'package:step_tracer/domain/repositories/step_activity_repository.dart';
import 'package:step_tracer/domain/usecases/step_activity_quality_rules.dart';

/// Health Connect implementation of [StepActivityRepository] with in-memory
/// session caching for stale fallback.
///
/// Freshness evaluation is configurable via [maxAge]. When [maxAge] is `null`,
/// cached readings remain current unless a refresh fails.
class HealthConnectStepRepository implements StepActivityRepository {
  HealthConnectStepRepository({
    required this._dataSource,
    this._rules = const StepActivityQualityRules(),
    DateTime Function()? now,
    this._maxAge,
  }) : _now = now ?? DateTime.now;

  final HealthConnectStepDataSource _dataSource;
  final StepActivityQualityRules _rules;
  final DateTime Function() _now;
  final Duration? _maxAge;
  final Map<DateTime, DailyStepActivity> _cache = {};

  @override
  Future<DailyStepActivity> getDailyActivity(DateTime reportingDate) async {
    final normalizedDate = DailyStepActivity.normalizeDate(reportingDate);
    final cached = _cache[normalizedDate];
    if (cached == null) {
      return DailyStepActivity.missing(reportingDate: normalizedDate);
    }

    final maxAge = _maxAge;
    if (maxAge == null) {
      return cached;
    }

    final evaluated = _rules.applyFreshness(
      activity: cached,
      now: _now(),
      maxAge: maxAge,
    );
    _cache[normalizedDate] = evaluated;
    return evaluated;
  }

  @override
  Future<DailyStepActivity> refreshDailyActivity(DateTime reportingDate) async {
    final normalizedDate = DailyStepActivity.normalizeDate(reportingDate);
    final previous = _cache[normalizedDate];
    final outcome = await _dataSource.readDailySteps(normalizedDate);

    final resolved = switch (outcome) {
      HealthConnectStepReadSuccess() => _rules.resolveSuccessfulRead(
        reportingDate: outcome.reportingDate,
        steps: outcome.steps,
        readAt: outcome.readAt,
      ),
      HealthConnectStepReadFailure() => _rules.resolveFailedRefresh(
        reportingDate: outcome.reportingDate,
        error: outcome.error,
        previous: previous,
      ),
    };

    _cache[normalizedDate] = resolved;
    return resolved;
  }
}
