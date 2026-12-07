import 'package:flutter_test/flutter_test.dart';
import 'package:step_tracer/data/datasources/health_connect_step_datasource.dart';
import 'package:step_tracer/data/repositories/health_connect_step_repository.dart';
import 'package:step_tracer/domain/entities/step_data_error.dart';
import 'package:step_tracer/domain/entities/step_data_status.dart';
import 'package:step_tracer/services/health_connect/health_connect_client.dart';

class _FakeHealthConnectStepClient implements HealthConnectStepClient {
  HealthConnectAvailabilityStatus availability =
      HealthConnectAvailabilityStatus.available;
  bool hasPermission = true;
  bool grantOnRequest = true;
  int totalSteps = 0;
  bool hasRecord = false;
  HealthConnectReadException? readException;

  DateTime? lastStartTime;
  DateTime? lastEndTime;
  int hasAnyStepRecordCalls = 0;

  @override
  Future<HealthConnectAvailabilityStatus> checkAvailability() async =>
      availability;

  @override
  Future<void> installHealthConnect() async {}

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
  }) async {
    lastStartTime = startTime;
    lastEndTime = endTime;
    if (readException != null) {
      throw readException!;
    }
    return totalSteps;
  }

  @override
  Future<bool> hasAnyStepRecord({
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    hasAnyStepRecordCalls += 1;
    if (readException != null) {
      throw readException!;
    }
    return hasRecord;
  }
}

void main() {
  late DateTime currentTime;
  late _FakeHealthConnectStepClient client;
  late HealthConnectStepDataSource dataSource;
  late HealthConnectStepRepository repository;

  setUp(() {
    currentTime = DateTime(2026, 12, 7, 17, 30);
    client = _FakeHealthConnectStepClient();
    dataSource = HealthConnectStepDataSource(
      client: client,
      now: () => currentTime,
    );
    repository = HealthConnectStepRepository(
      dataSource: dataSource,
      now: () => currentTime,
    );
  });

  group('HealthConnectStepRepository', () {
    test('queries from local midnight to current time for Today', () async {
      client.totalSteps = 4321;

      final activity = await repository.refreshDailyActivity(currentTime);

      expect(client.lastStartTime, DateTime(2026, 12, 7));
      expect(client.lastEndTime, currentTime);
      expect(client.hasAnyStepRecordCalls, 0);
      expect(activity.status, StepDataStatus.available);
      expect(activity.steps, 4321);
      expect(activity.lastSuccessfulReadAt, currentTime);
      expect(activity.isStale, isFalse);
    });

    test(
      'distinguishes empty interval (missing) from legitimate 0 steps',
      () async {
        client.totalSteps = 0;
        client.hasRecord = false;

        final missing = await repository.refreshDailyActivity(currentTime);
        expect(missing.status, StepDataStatus.missing);
        expect(missing.steps, isNull);
        expect(missing.isMissing, isTrue);
        expect(client.hasAnyStepRecordCalls, 1);

        client.hasRecord = true;
        final validZero = await repository.refreshDailyActivity(currentTime);
        expect(validZero.status, StepDataStatus.available);
        expect(validZero.steps, 0);
        expect(validZero.isMissing, isFalse);
        expect(client.hasAnyStepRecordCalls, 2);
      },
    );

    test('keeps unavailable separate from permissionDenied when no prior data exists', () async {
      client.availability =
          HealthConnectAvailabilityStatus.needsUpdateOrInstall;
      final unavailable = await repository.refreshDailyActivity(currentTime);

      expect(unavailable.status, StepDataStatus.unavailable);
      expect(unavailable.steps, isNull);
      expect(unavailable.error?.type, StepDataErrorType.sourceUnavailable);

      client.availability = HealthConnectAvailabilityStatus.available;
      client.hasPermission = false;
      final denied = await repository.refreshDailyActivity(currentTime);

      expect(denied.status, StepDataStatus.unavailable);
      expect(denied.steps, isNull);
      expect(denied.error?.type, StepDataErrorType.permissionDenied);
    });

    test('preserves previous trustworthy reading as stale when refresh fails or permission is revoked', () async {
      final firstReadTime = currentTime;
      client.totalSteps = 6150;
      final initial = await repository.refreshDailyActivity(currentTime);
      expect(initial.steps, 6150);
      expect(initial.status, StepDataStatus.available);

      currentTime = DateTime(2026, 12, 7, 18, 0);
      client.hasPermission = false;

      final afterRevoke = await repository.refreshDailyActivity(currentTime);
      expect(afterRevoke.status, StepDataStatus.stale);
      expect(afterRevoke.isStale, isTrue);
      expect(afterRevoke.steps, 6150);
      expect(afterRevoke.lastSuccessfulReadAt, firstReadTime);
      expect(afterRevoke.error?.type, StepDataErrorType.permissionDenied);

      currentTime = DateTime(2026, 12, 7, 18, 15);
      client.hasPermission = true;
      client.readException = const HealthConnectReadException(
        kind: HealthConnectFailureKind.rateLimited,
        message: 'Quota exceeded',
      );

      final afterReadError = await repository.refreshDailyActivity(currentTime);
      expect(afterReadError.status, StepDataStatus.stale);
      expect(afterReadError.steps, 6150);
      expect(afterReadError.lastSuccessfulReadAt, firstReadTime);
      expect(afterReadError.error?.type, StepDataErrorType.readFailed);
    });

    test(
      'read failure with no prior trustworthy reading yields failed',
      () async {
        client.readException = const HealthConnectReadException(
          kind: HealthConnectFailureKind.readFailed,
          message: 'IPC failure',
        );

        final failed = await repository.refreshDailyActivity(currentTime);

        expect(failed.status, StepDataStatus.failed);
        expect(failed.steps, isNull);
        expect(failed.error?.type, StepDataErrorType.readFailed);
      },
    );

    test(
      'does not enforce a time-based stale threshold unless maxAge is injected',
      () async {
        client.totalSteps = 2500;
        await repository.refreshDailyActivity(currentTime);

        currentTime = currentTime.add(const Duration(hours: 6));
        final withoutMaxAge = await repository.getDailyActivity(currentTime);
        expect(withoutMaxAge.status, StepDataStatus.available);
        expect(withoutMaxAge.isStale, isFalse);

        final expiringRepository = HealthConnectStepRepository(
          dataSource: dataSource,
          now: () => currentTime,
          maxAge: const Duration(hours: 1),
        );
        currentTime = DateTime(2026, 12, 7, 12, 0);
        await expiringRepository.refreshDailyActivity(currentTime);

        currentTime = DateTime(2026, 12, 7, 13, 30);
        final expired = await expiringRepository.getDailyActivity(currentTime);
        expect(expired.status, StepDataStatus.stale);
        expect(expired.isStale, isTrue);
        expect(expired.steps, 2500);
      },
    );
  });
}
