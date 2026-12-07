import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:step_tracer/data/datasources/health_connect_step_datasource.dart';
import 'package:step_tracer/data/repositories/health_connect_step_repository.dart';
import 'package:step_tracer/presentation/screens/today_screen.dart';
import 'package:step_tracer/presentation/viewmodels/today_viewmodel.dart';
import 'package:step_tracer/services/health_connect/health_connect_client.dart';

class _FakeTodayHealthClient implements HealthConnectStepClient {
  HealthConnectAvailabilityStatus availability =
      HealthConnectAvailabilityStatus.available;
  bool hasPermission = false;
  bool grantOnRequest = true;
  int totalSteps = 0;
  bool hasRecord = false;
  HealthConnectReadException? readException;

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
    if (readException != null) {
      throw readException!;
    }
    return hasRecord;
  }
}

void main() {
  late DateTime now;
  late _FakeTodayHealthClient client;
  late TodayViewModel viewModel;

  setUp(() {
    now = DateTime(2026, 12, 7, 17, 50);
    client = _FakeTodayHealthClient();
    final dataSource = HealthConnectStepDataSource(
      client: client,
      now: () => now,
    );
    final repository = HealthConnectStepRepository(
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

  Widget buildSubject() => MaterialApp(
    home: Scaffold(body: TodayScreen(viewModel: viewModel)),
  );

  testWidgets('shows rationale and loads steps when user grants access', (
    WidgetTester tester,
  ) async {
    client.totalSteps = 8420;
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Connect Health Connect'), findsOneWidget);
    expect(find.text('Grant step access'), findsOneWidget);

    await tester.tap(find.text('Grant step access'));
    await tester.pumpAndSettle();

    expect(find.text('8,420'), findsOneWidget);
    expect(find.text('steps'), findsOneWidget);
  });

  testWidgets('distinguishes missing data from legitimate 0 steps', (
    WidgetTester tester,
  ) async {
    client.hasPermission = true;
    client.totalSteps = 0;
    client.hasRecord = false;

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('No step data yet'), findsOneWidget);
    expect(find.text('0'), findsNothing);

    client.hasRecord = true;
    await tester.tap(find.text('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('0'), findsOneWidget);
    expect(find.text('steps'), findsOneWidget);
  });

  testWidgets(
    'shows stale banner while preserving previous count when refresh fails',
    (WidgetTester tester) async {
      client.hasPermission = true;
      client.totalSteps = 3210;

      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      expect(find.text('3,210'), findsOneWidget);

      client.hasPermission = false;
      await tester.tap(find.byTooltip("Refresh today's steps"));
      await tester.pumpAndSettle();

      expect(find.text('3,210'), findsOneWidget);
      expect(find.text('Stale data'), findsOneWidget);
      expect(find.text('Grant step access'), findsOneWidget);
    },
  );

  testWidgets('shows install prompt when Health Connect needs update/install', (
    WidgetTester tester,
  ) async {
    client.availability = HealthConnectAvailabilityStatus.needsUpdateOrInstall;

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Install or update Health Connect'), findsOneWidget);
    expect(find.text('Install Health Connect'), findsOneWidget);
  });

  testWidgets('shows unavailable message when Health Connect is unsupported', (
    WidgetTester tester,
  ) async {
    client.availability = HealthConnectAvailabilityStatus.unavailable;

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Health Connect is unavailable'), findsOneWidget);
  });

  testWidgets('shows denied state when permission request is declined', (
    WidgetTester tester,
  ) async {
    client.grantOnRequest = false;

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Grant step access'));
    await tester.pumpAndSettle();

    expect(find.text('Step permission not granted'), findsOneWidget);
    expect(find.text('Grant step access'), findsOneWidget);
  });
}

