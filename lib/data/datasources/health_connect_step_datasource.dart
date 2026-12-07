import 'package:step_tracer/domain/entities/daily_step_activity.dart';
import 'package:step_tracer/domain/entities/step_data_error.dart';
import 'package:step_tracer/services/health_connect/health_connect_client.dart';

/// Current Health Connect availability and step-read permission state.
class HealthConnectConnectionStatus {
  const HealthConnectConnectionStatus({
    required this.availability,
    required this.hasPermission,
  });

  final HealthConnectAvailabilityStatus availability;
  final bool hasPermission;

  bool get isReadyToRead =>
      availability == HealthConnectAvailabilityStatus.available &&
      hasPermission;
}

/// Outcome of reading a day's steps from Health Connect.
sealed class HealthConnectStepReadOutcome {
  const HealthConnectStepReadOutcome();
}

/// Completed read from Health Connect. [steps] is `null` when no step records
/// exist in the queried interval.
class HealthConnectStepReadSuccess extends HealthConnectStepReadOutcome {
  const HealthConnectStepReadSuccess({
    required this.reportingDate,
    required this.steps,
    required this.readAt,
  });

  final DateTime reportingDate;
  final int? steps;
  final DateTime readAt;
}

/// Failed or blocked read from Health Connect.
class HealthConnectStepReadFailure extends HealthConnectStepReadOutcome {
  const HealthConnectStepReadFailure({
    required this.reportingDate,
    required this.error,
    required this.availability,
  });

  final DateTime reportingDate;
  final StepDataError error;
  final HealthConnectAvailabilityStatus availability;
}

/// Abstraction for checking and requesting Health Connect step access.
abstract interface class HealthConnectAccessGateway {
  Future<HealthConnectConnectionStatus> checkConnectionStatus();

  Future<HealthConnectConnectionStatus> requestStepPermission();

  Future<void> installHealthConnect();
}

/// Reads daily step aggregates from Health Connect and preserves the
/// distinction between absent data (`steps == null`) and legitimate `0` steps.
class HealthConnectStepDataSource implements HealthConnectAccessGateway {
  HealthConnectStepDataSource({required this._client, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final HealthConnectStepClient _client;
  final DateTime Function() _now;

  @override
  Future<HealthConnectConnectionStatus> checkConnectionStatus() async {
    final availability = await _client.checkAvailability();
    if (availability != HealthConnectAvailabilityStatus.available) {
      return HealthConnectConnectionStatus(
        availability: availability,
        hasPermission: false,
      );
    }

    try {
      final hasPermission = await _client.hasStepReadPermission();
      return HealthConnectConnectionStatus(
        availability: availability,
        hasPermission: hasPermission,
      );
    } on HealthConnectReadException catch (error) {
      if (error.kind == HealthConnectFailureKind.needsUpdateOrInstall) {
        return const HealthConnectConnectionStatus(
          availability: HealthConnectAvailabilityStatus.needsUpdateOrInstall,
          hasPermission: false,
        );
      }
      if (error.kind == HealthConnectFailureKind.unavailable) {
        return const HealthConnectConnectionStatus(
          availability: HealthConnectAvailabilityStatus.unavailable,
          hasPermission: false,
        );
      }
      return HealthConnectConnectionStatus(
        availability: availability,
        hasPermission: false,
      );
    }
  }

  @override
  Future<HealthConnectConnectionStatus> requestStepPermission() async {
    final status = await checkConnectionStatus();
    if (status.availability != HealthConnectAvailabilityStatus.available) {
      return status;
    }
    if (status.hasPermission) {
      return status;
    }

    try {
      final granted = await _client.requestStepReadPermission();
      return HealthConnectConnectionStatus(
        availability: HealthConnectAvailabilityStatus.available,
        hasPermission: granted,
      );
    } on HealthConnectReadException catch (error) {
      if (error.kind == HealthConnectFailureKind.needsUpdateOrInstall) {
        return const HealthConnectConnectionStatus(
          availability: HealthConnectAvailabilityStatus.needsUpdateOrInstall,
          hasPermission: false,
        );
      }
      if (error.kind == HealthConnectFailureKind.unavailable) {
        return const HealthConnectConnectionStatus(
          availability: HealthConnectAvailabilityStatus.unavailable,
          hasPermission: false,
        );
      }
      return const HealthConnectConnectionStatus(
        availability: HealthConnectAvailabilityStatus.available,
        hasPermission: false,
      );
    }
  }

  @override
  Future<void> installHealthConnect() => _client.installHealthConnect();

  /// Reads step data for [reportingDate] within `[startOfDay, endOfWindow]`.
  Future<HealthConnectStepReadOutcome> readDailySteps(
    DateTime reportingDate,
  ) async {
    final now = _now();
    final normalizedDate = DailyStepActivity.normalizeDate(reportingDate);
    final normalizedNowDate = DailyStepActivity.normalizeDate(now);

    final startTime = normalizedDate;
    final endTime = normalizedDate == normalizedNowDate
        ? (now.isBefore(startTime) ? startTime : now)
        : DateTime(
            normalizedDate.year,
            normalizedDate.month,
            normalizedDate.day,
            23,
            59,
            59,
            999,
          );

    final status = await checkConnectionStatus();
    if (status.availability == HealthConnectAvailabilityStatus.unavailable) {
      return HealthConnectStepReadFailure(
        reportingDate: normalizedDate,
        availability: status.availability,
        error: StepDataError(
          type: StepDataErrorType.sourceUnavailable,
          message: 'Health Connect is not available on this device.',
          occurredAt: now,
        ),
      );
    }

    if (status.availability ==
        HealthConnectAvailabilityStatus.needsUpdateOrInstall) {
      return HealthConnectStepReadFailure(
        reportingDate: normalizedDate,
        availability: status.availability,
        error: StepDataError(
          type: StepDataErrorType.sourceUnavailable,
          message: 'Health Connect needs to be installed or updated.',
          occurredAt: now,
        ),
      );
    }

    if (!status.hasPermission) {
      return HealthConnectStepReadFailure(
        reportingDate: normalizedDate,
        availability: status.availability,
        error: StepDataError(
          type: StepDataErrorType.permissionDenied,
          message:
              'Step read permission has not been granted in Health Connect.',
          occurredAt: now,
        ),
      );
    }

    try {
      final totalSteps = await _client.readTotalStepsInInterval(
        startTime: startTime,
        endTime: endTime,
      );

      if (totalSteps > 0) {
        return HealthConnectStepReadSuccess(
          reportingDate: normalizedDate,
          steps: totalSteps,
          readAt: now,
        );
      }

      // `health` coalesces empty aggregate intervals to 0. Verify whether any
      // step record actually exists before treating 0 as trustworthy data.
      final hasRecords = await _client.hasAnyStepRecord(
        startTime: startTime,
        endTime: endTime,
      );

      return HealthConnectStepReadSuccess(
        reportingDate: normalizedDate,
        steps: hasRecords ? 0 : null,
        readAt: now,
      );
    } on HealthConnectReadException catch (exception) {
      final errorType = switch (exception.kind) {
        HealthConnectFailureKind.permissionDenied =>
          StepDataErrorType.permissionDenied,
        HealthConnectFailureKind.unavailable ||
        HealthConnectFailureKind.needsUpdateOrInstall =>
          StepDataErrorType.sourceUnavailable,
        HealthConnectFailureKind.rateLimited ||
        HealthConnectFailureKind.readFailed => StepDataErrorType.readFailed,
        HealthConnectFailureKind.unknown => StepDataErrorType.unknown,
      };

      final failureAvailability = switch (exception.kind) {
        HealthConnectFailureKind.needsUpdateOrInstall =>
          HealthConnectAvailabilityStatus.needsUpdateOrInstall,
        HealthConnectFailureKind.unavailable =>
          HealthConnectAvailabilityStatus.unavailable,
        _ => HealthConnectAvailabilityStatus.available,
      };

      return HealthConnectStepReadFailure(
        reportingDate: normalizedDate,
        availability: failureAvailability,
        error: StepDataError(
          type: errorType,
          message: exception.message,
          occurredAt: now,
        ),
      );
    } catch (error) {
      return HealthConnectStepReadFailure(
        reportingDate: normalizedDate,
        availability: HealthConnectAvailabilityStatus.available,
        error: StepDataError(
          type: StepDataErrorType.unknown,
          message: error.toString(),
          occurredAt: now,
        ),
      );
    }
  }
}
