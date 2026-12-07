import 'package:flutter_test/flutter_test.dart';
import 'package:step_tracer/data/datasources/health_connect_step_datasource.dart';
import 'package:step_tracer/data/repositories/health_connect_step_repository.dart';
import 'package:step_tracer/domain/entities/step_data_error.dart';
import 'package:step_tracer/domain/entities/step_data_status.dart';
import 'package:step_tracer/presentation/viewmodels/today_viewmodel.dart';
import 'package:step_tracer/services/health_connect/health_connect_client.dart';

class _FakeClient implements HealthConnectStepClient {
  HealthConnectAvailabilityStatus availability =
      HealthConnectAvailabilityStatus.available;
  bool hasPermission = false;
  bool grantOnRequest = true;
  int totalSteps = 0;
  bool hasRecord = false;
  int installCalls = 0;

  @override
  Future<HealthConnectAvailabilityStatus> checkAvailability() async =>
      availability;

  @override
  Future<void> installHealthConnect() async {
    installCalls += 1;
    availability = HealthConnectAvailabilityStatus.available;
  }

  @override
  Future<bool> hasStepReadPermission() async => hasPermission;

  @override
  Future<bool> requestStepReadPermission() async {
    hasPermission = grantOnRequest;
    return grantOnRequest;
  }

  @override
  Future<int> readTotalStepsInInterval({
    required DateTime startTime,
    required DateTime endTime,
  }) async => totalSteps;

  @override
  Future<bool> hasAnyStepRecord({
    required DateTime startTime,
    required DateTime endTime,
  }) async => hasRecord;
}

void main() {
  late DateTime now;
  late _FakeClient client;
  late HealthConnectStepDataSource dataSource;
  late HealthConnectStepRepository repository;
  late TodayViewModel viewModel;

  setUp(() {
    now = DateTime(2026, 12, 7, 17, 45);
    client = _FakeClient();
    dataSource = HealthConnectStepDataSource(client: client, now: () => now);
    repository = HealthConnectStepRepository(
      dataSource: dataSource,
      now: () => now,
    );
    viewModel = TodayViewModel(
      repository: repository,
      accessGateway: dataSource,
      now: () => now,
    );
  });

  tearDown(() {
    viewModel.dispose();
  });

  group('TodayViewModel', () {
    test('handles permission grant flow and loads today steps', () async {
      client.totalSteps = 5432;

      await viewModel.load();
      expect(viewModel.needsPermissionRationale, isTrue);
      expect(viewModel.hasAttemptedPermissionRequest, isFalse);
      expect(viewModel.activity?.status, StepDataStatus.unavailable);
      expect(
        viewModel.activity?.error?.type,
        StepDataErrorType.permissionDenied,
      );

      client.grantOnRequest = true;
      await viewModel.requestPermission();

      expect(viewModel.hasAttemptedPermissionRequest, isTrue);
      expect(viewModel.hasPermission, isTrue);
      expect(viewModel.needsPermissionRationale, isFalse);
      expect(viewModel.activity?.status, StepDataStatus.available);
      expect(viewModel.activity?.steps, 5432);
    });

    test('handles permission denial without fabricating step count', () async {
      client.grantOnRequest = false;

      await viewModel.load();
      await viewModel.requestPermission();

      expect(viewModel.hasAttemptedPermissionRequest, isTrue);
      expect(viewModel.hasPermission, isFalse);
      expect(viewModel.activity?.status, StepDataStatus.unavailable);
      expect(viewModel.activity?.steps, isNull);
      expect(
        viewModel.activity?.error?.type,
        StepDataErrorType.permissionDenied,
      );
    });

    test('installHealthConnect triggers install flow and reloads', () async {
      client.availability =
          HealthConnectAvailabilityStatus.needsUpdateOrInstall;
      client.hasPermission = true;
      client.totalSteps = 1200;

      await viewModel.load();
      expect(viewModel.canInstallHealthConnect, isTrue);
      expect(viewModel.activity?.status, StepDataStatus.unavailable);

      await viewModel.installHealthConnect();

      expect(client.installCalls, 1);
      expect(viewModel.canInstallHealthConnect, isFalse);
      expect(viewModel.activity?.status, StepDataStatus.available);
      expect(viewModel.activity?.steps, 1200);
    });
  });
}
