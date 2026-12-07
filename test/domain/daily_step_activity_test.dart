import 'package:flutter_test/flutter_test.dart';
import 'package:step_tracer/domain/entities/daily_step_activity.dart';
import 'package:step_tracer/domain/entities/step_data_error.dart';
import 'package:step_tracer/domain/entities/step_data_status.dart';
import 'package:step_tracer/domain/usecases/step_activity_quality_rules.dart';

void main() {
  const rules = StepActivityQualityRules();
  final date = DateTime(2026, 12, 7, 15, 30);
  final normalizedDate = DateTime(2026, 12, 7);
  final readAt = DateTime(2026, 12, 7, 15, 0);
  final later = DateTime(2026, 12, 7, 16, 0);

  group('DailyStepActivity invariants', () {
    test('0 steps is valid available data', () {
      final zeroSteps = DailyStepActivity.available(
        reportingDate: date,
        steps: 0,
        readAt: readAt,
      );

      expect(zeroSteps.reportingDate, normalizedDate);
      expect(zeroSteps.steps, 0);
      expect(zeroSteps.status, StepDataStatus.available);
      expect(zeroSteps.hasStepCount, isTrue);
      expect(zeroSteps.hasTrustworthyValue, isTrue);
      expect(zeroSteps.isMissing, isFalse);
      expect(zeroSteps.isStale, isFalse);
      expect(zeroSteps.lastSuccessfulReadAt, readAt);
      expect(zeroSteps.error, isNull);
    });

    test('missing data is not equivalent to zero steps', () {
      final missing = DailyStepActivity.missing(
        reportingDate: date,
        checkedAt: readAt,
      );
      final zeroSteps = DailyStepActivity.available(
        reportingDate: date,
        steps: 0,
        readAt: readAt,
      );

      expect(missing.status, StepDataStatus.missing);
      expect(missing.steps, isNull);
      expect(missing.hasStepCount, isFalse);
      expect(missing.hasTrustworthyValue, isFalse);
      expect(missing.isMissing, isTrue);
      expect(missing, isNot(equals(zeroSteps)));
    });

    test('all explicit status values are represented distinctly', () {
      final error = StepDataError(
        type: StepDataErrorType.readFailed,
        message: 'Read failed',
        occurredAt: later,
      );
      final unavailableError = StepDataError(
        type: StepDataErrorType.permissionDenied,
        message: 'Permission denied',
        occurredAt: later,
      );

      final states = [
        DailyStepActivity.available(
          reportingDate: date,
          steps: 4200,
          readAt: readAt,
        ),
        DailyStepActivity.partial(
          reportingDate: date,
          steps: 1200,
          readAt: readAt,
        ),
        DailyStepActivity.stale(
          reportingDate: date,
          steps: 4200,
          lastSuccessfulReadAt: readAt,
        ),
        DailyStepActivity.missing(reportingDate: date),
        DailyStepActivity.failed(reportingDate: date, error: error),
        DailyStepActivity.unavailable(
          reportingDate: date,
          error: unavailableError,
        ),
      ];

      expect(
        states.map((s) => s.status).toSet(),
        equals({
          StepDataStatus.available,
          StepDataStatus.partial,
          StepDataStatus.stale,
          StepDataStatus.missing,
          StepDataStatus.failed,
          StepDataStatus.unavailable,
        }),
      );
    });

    test('rejects negative step counts', () {
      expect(
        () => DailyStepActivity.available(
          reportingDate: date,
          steps: -1,
          readAt: readAt,
        ),
        throwsArgumentError,
      );
    });

    test('stale data retains its previous trustworthy step count', () {
      final fresh = DailyStepActivity.available(
        reportingDate: date,
        steps: 6850,
        readAt: readAt,
      );

      final stale = rules.applyFreshness(
        activity: fresh,
        now: later,
        maxAge: const Duration(minutes: 30),
      );

      expect(stale.status, StepDataStatus.stale);
      expect(stale.isStale, isTrue);
      expect(stale.steps, 6850);
      expect(stale.lastSuccessfulReadAt, readAt);
      expect(stale.hasTrustworthyValue, isTrue);
      expect(stale.error, isNull);
    });

    test('applyFreshness keeps data current within maxAge', () {
      final fresh = DailyStepActivity.partial(
        reportingDate: date,
        steps: 2500,
        readAt: readAt,
      );

      final evaluated = rules.applyFreshness(
        activity: fresh,
        now: readAt.add(const Duration(minutes: 15)),
        maxAge: const Duration(minutes: 30),
      );

      expect(evaluated, equals(fresh));
      expect(evaluated.status, StepDataStatus.partial);
      expect(evaluated.isStale, isFalse);
    });
  });

  group('StepActivityQualityRules refresh resolution', () {
    test(
      'resolveSuccessfulRead maps null steps to missing and 0 to available',
      () {
        final missingResult = rules.resolveSuccessfulRead(
          reportingDate: date,
          steps: null,
          readAt: readAt,
        );
        final zeroResult = rules.resolveSuccessfulRead(
          reportingDate: date,
          steps: 0,
          readAt: readAt,
        );
        final partialResult = rules.resolveSuccessfulRead(
          reportingDate: date,
          steps: 900,
          readAt: readAt,
          isPartial: true,
        );

        expect(missingResult.status, StepDataStatus.missing);
        expect(missingResult.steps, isNull);

        expect(zeroResult.status, StepDataStatus.available);
        expect(zeroResult.steps, 0);

        expect(partialResult.status, StepDataStatus.partial);
        expect(partialResult.steps, 900);
      },
    );

    test(
      'failed refresh does not overwrite previous trustworthy step count',
      () {
        final previous = DailyStepActivity.available(
          reportingDate: date,
          steps: 7420,
          readAt: readAt,
        );
        final error = StepDataError(
          type: StepDataErrorType.readFailed,
          message: 'Temporary read failure',
          occurredAt: later,
        );

        final result = rules.resolveFailedRefresh(
          reportingDate: date,
          error: error,
          previous: previous,
        );

        expect(result.status, StepDataStatus.stale);
        expect(result.isStale, isTrue);
        expect(result.steps, 7420);
        expect(result.lastSuccessfulReadAt, readAt);
        expect(result.error, error);
        expect(result.hasTrustworthyValue, isTrue);
      },
    );

    test('failed refresh preserves a legitimate 0 step reading as stale', () {
      final previousZero = DailyStepActivity.available(
        reportingDate: date,
        steps: 0,
        readAt: readAt,
      );
      final error = StepDataError(
        type: StepDataErrorType.readFailed,
        message: 'Read failed',
        occurredAt: later,
      );

      final result = rules.resolveFailedRefresh(
        reportingDate: date,
        error: error,
        previous: previousZero,
      );

      expect(result.status, StepDataStatus.stale);
      expect(result.isStale, isTrue);
      expect(result.steps, 0);
      expect(result.lastSuccessfulReadAt, readAt);
      expect(result.error, error);
    });

    test('failed refresh without trustworthy prior data yields failed or unavailable with null steps', () {
      final readError = StepDataError(
        type: StepDataErrorType.readFailed,
        message: 'Read error',
        occurredAt: later,
      );
      final permissionError = StepDataError(
        type: StepDataErrorType.permissionDenied,
        message: 'Permission denied',
        occurredAt: later,
      );

      final failedResult = rules.resolveFailedRefresh(
        reportingDate: date,
        error: readError,
        previous: DailyStepActivity.missing(reportingDate: date),
      );
      final unavailableResult = rules.resolveFailedRefresh(
        reportingDate: date,
        error: permissionError,
      );

      expect(failedResult.status, StepDataStatus.failed);
      expect(failedResult.steps, isNull);
      expect(failedResult.error, readError);

      expect(unavailableResult.status, StepDataStatus.unavailable);
      expect(unavailableResult.steps, isNull);
      expect(unavailableResult.error, permissionError);
    });

    test(
      'failed refresh does not reuse previous reading from a different date',
      () {
        final yesterday = DailyStepActivity.available(
          reportingDate: DateTime(2026, 12, 6),
          steps: 9000,
          readAt: DateTime(2026, 12, 6, 22, 0),
        );
        final error = StepDataError(
          type: StepDataErrorType.readFailed,
          message: 'Read failed',
          occurredAt: later,
        );

        final result = rules.resolveFailedRefresh(
          reportingDate: date,
          error: error,
          previous: yesterday,
        );

        expect(result.reportingDate, normalizedDate);
        expect(result.status, StepDataStatus.failed);
        expect(result.steps, isNull);
      },
    );
  });
}
