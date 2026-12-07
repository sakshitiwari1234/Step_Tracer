import 'package:flutter/foundation.dart';
import 'package:step_tracer/data/datasources/health_connect_step_datasource.dart';
import 'package:step_tracer/domain/entities/daily_step_activity.dart';
import 'package:step_tracer/domain/repositories/step_activity_repository.dart';
import 'package:step_tracer/services/health_connect/health_connect_client.dart';

/// ViewModel managing Today's Health Connect availability, permission flow,
/// and [DailyStepActivity] state.
class TodayViewModel extends ChangeNotifier {
  TodayViewModel({
    required this._repository,
    required this._accessGateway,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final StepActivityRepository _repository;
  final HealthConnectAccessGateway _accessGateway;
  final DateTime Function() _now;

  DailyStepActivity? _activity;
  HealthConnectAvailabilityStatus? _availability;
  bool _hasPermission = false;
  bool _hasAttemptedPermissionRequest = false;
  bool _isLoading = false;
  bool _isRequestingPermission = false;
  bool _disposed = false;

  DateTime get reportingDate => DailyStepActivity.normalizeDate(_now());

  DailyStepActivity? get activity => _activity;

  HealthConnectAvailabilityStatus? get availability => _availability;

  bool get hasPermission => _hasPermission;

  bool get hasAttemptedPermissionRequest => _hasAttemptedPermissionRequest;

  bool get isLoading => _isLoading;

  bool get isRequestingPermission => _isRequestingPermission;

  bool get needsPermissionRationale =>
      _availability == HealthConnectAvailabilityStatus.available &&
      !_hasPermission;

  bool get canInstallHealthConnect =>
      _availability == HealthConnectAvailabilityStatus.needsUpdateOrInstall;

  /// Checks Health Connect availability/permission and refreshes Today's data.
  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _notifySafely();

    try {
      final connection = await _accessGateway.checkConnectionStatus();
      _availability = connection.availability;
      _hasPermission = connection.hasPermission;
      _activity = await _repository.refreshDailyActivity(reportingDate);
    } finally {
      _isLoading = false;
      _notifySafely();
    }
  }

  /// Refreshes Today's step count, preserving any prior trustworthy reading as
  /// stale if the refresh fails.
  Future<void> refresh() => load();

  /// Requests read-only Health Connect step permission and reads Today's steps
  /// if granted.
  Future<void> requestPermission() async {
    if (_isRequestingPermission || _isLoading) return;
    _isRequestingPermission = true;
    _notifySafely();

    try {
      final connection = await _accessGateway.requestStepPermission();
      _availability = connection.availability;
      _hasPermission = connection.hasPermission;
      _hasAttemptedPermissionRequest = true;
      _activity = await _repository.refreshDailyActivity(reportingDate);
    } finally {
      _isRequestingPermission = false;
      _notifySafely();
    }
  }

  /// Opens Health Connect install/update flow and rechecks availability.
  Future<void> installHealthConnect() async {
    if (_isLoading) return;
    await _accessGateway.installHealthConnect();
    await load();
  }

  void _notifySafely() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
