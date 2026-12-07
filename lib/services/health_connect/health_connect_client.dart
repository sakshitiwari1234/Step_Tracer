import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:health/health.dart';

/// Availability of Google Health Connect on the current device.
enum HealthConnectAvailabilityStatus {
  available,
  needsUpdateOrInstall,
  unavailable,
}

/// High-level failure categories surfaced by [HealthConnectStepClient].
enum HealthConnectFailureKind {
  unavailable,
  needsUpdateOrInstall,
  permissionDenied,
  rateLimited,
  readFailed,
  unknown,
}

/// Exception thrown when a Health Connect availability, permission, or read call
/// fails.
class HealthConnectReadException implements Exception {
  const HealthConnectReadException({required this.kind, required this.message});

  final HealthConnectFailureKind kind;
  final String message;

  @override
  String toString() => 'HealthConnectReadException($kind): $message';
}

/// Service boundary around the Android Health Connect plugin.
abstract interface class HealthConnectStepClient {
  Future<HealthConnectAvailabilityStatus> checkAvailability();

  Future<void> installHealthConnect();

  Future<bool> hasStepReadPermission();

  Future<bool> requestStepReadPermission();

  /// Reads Health Connect's deduplicated step total in `[startTime, endTime]`.
  Future<int> readTotalStepsInInterval({
    required DateTime startTime,
    required DateTime endTime,
  });

  /// Checks whether at least one `STEPS` record exists in `[startTime, endTime]`.
  ///
  /// Used to distinguish a legitimate `0` step record from an empty interval.
  Future<bool> hasAnyStepRecord({
    required DateTime startTime,
    required DateTime endTime,
  });
}

/// Production implementation backed by `package:health`.
class PluginHealthConnectStepClient implements HealthConnectStepClient {
  PluginHealthConnectStepClient({Health? health})
    : _health = health ?? Health();

  static const List<HealthDataType> _stepTypes = [HealthDataType.STEPS];
  static const List<HealthDataAccess> _readPermissions = [
    HealthDataAccess.READ,
  ];

  final Health _health;
  bool _configured = false;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _ensureConfigured() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<HealthConnectAvailabilityStatus> checkAvailability() async {
    if (!_isAndroid) {
      return HealthConnectAvailabilityStatus.unavailable;
    }

    await _ensureConfigured();
    final sdkStatus = await _health.getHealthConnectSdkStatus();
    return switch (sdkStatus) {
      HealthConnectSdkStatus.sdkAvailable =>
        HealthConnectAvailabilityStatus.available,
      HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired =>
        HealthConnectAvailabilityStatus.needsUpdateOrInstall,
      HealthConnectSdkStatus.sdkUnavailable ||
      null => HealthConnectAvailabilityStatus.unavailable,
    };
  }

  @override
  Future<void> installHealthConnect() async {
    if (!_isAndroid) return;
    await _ensureConfigured();
    await _health.installHealthConnect();
  }

  @override
  Future<bool> hasStepReadPermission() async {
    if (!_isAndroid) return false;
    await _ensureConfigured();
    try {
      final granted = await _health.hasPermissions(
        _stepTypes,
        permissions: _readPermissions,
      );
      return granted == true;
    } catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<bool> requestStepReadPermission() async {
    if (!_isAndroid) return false;
    await _ensureConfigured();
    try {
      final requested = await _health.requestAuthorization(
        _stepTypes,
        permissions: _readPermissions,
      );
      if (!requested) return false;
      return await hasStepReadPermission();
    } catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<int> readTotalStepsInInterval({
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    if (!_isAndroid) {
      throw const HealthConnectReadException(
        kind: HealthConnectFailureKind.unavailable,
        message: 'Health Connect is only available on Android.',
      );
    }

    await _ensureConfigured();
    try {
      return await _health.getTotalStepsInInterval(startTime, endTime);
    } catch (error) {
      throw _mapError(error);
    }
  }

  @override
  Future<bool> hasAnyStepRecord({
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    if (!_isAndroid) {
      throw const HealthConnectReadException(
        kind: HealthConnectFailureKind.unavailable,
        message: 'Health Connect is only available on Android.',
      );
    }

    await _ensureConfigured();
    try {
      final points = await _health.getHealthDataFromTypes(
        types: _stepTypes,
        startTime: startTime,
        endTime: endTime,
        limit: 1,
      );
      return points.isNotEmpty;
    } catch (error) {
      throw _mapError(error);
    }
  }

  HealthConnectReadException _mapError(Object error) {
    if (error is HealthConnectReadException) {
      return error;
    }

    if (error is HealthPlatformException) {
      return switch (error.errorCode) {
        HealthErrorCode.permissionDenied => HealthConnectReadException(
          kind: HealthConnectFailureKind.permissionDenied,
          message: error.cause,
        ),
        HealthErrorCode.rateLimitExceeded => HealthConnectReadException(
          kind: HealthConnectFailureKind.rateLimited,
          message: error.cause,
        ),
        HealthErrorCode.unavailable => HealthConnectReadException(
          kind: HealthConnectFailureKind.unavailable,
          message: error.cause,
        ),
        HealthErrorCode.notSupported ||
        HealthErrorCode.invalidArgument ||
        HealthErrorCode.deviceLocked ||
        HealthErrorCode.dataTooLarge => HealthConnectReadException(
          kind: HealthConnectFailureKind.readFailed,
          message: error.cause,
        ),
        HealthErrorCode.unknown => HealthConnectReadException(
          kind: HealthConnectFailureKind.unknown,
          message: error.cause,
        ),
      };
    }

    if (error is UnsupportedError) {
      final message = error.message ?? 'Health Connect is unavailable.';
      final needsUpdate =
          message.toLowerCase().contains('installHealthConnect') ||
          message.toLowerCase().contains('installed or updated');
      return HealthConnectReadException(
        kind: needsUpdate
            ? HealthConnectFailureKind.needsUpdateOrInstall
            : HealthConnectFailureKind.unavailable,
        message: message,
      );
    }

    if (error is PlatformException) {
      return HealthConnectReadException(
        kind: HealthConnectFailureKind.readFailed,
        message: error.message ?? error.code,
      );
    }

    return HealthConnectReadException(
      kind: HealthConnectFailureKind.unknown,
      message: error.toString(),
    );
  }
}
