import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:step_tracer/core/theme/app_theme.dart';
import 'package:step_tracer/data/datasources/health_connect_step_datasource.dart';
import 'package:step_tracer/data/repositories/health_connect_step_repository.dart';
import 'package:step_tracer/main.dart';
import 'package:step_tracer/presentation/screens/history_screen.dart';
import 'package:step_tracer/presentation/screens/insights_screen.dart';
import 'package:step_tracer/presentation/screens/settings_screen.dart';
import 'package:step_tracer/presentation/screens/today_screen.dart';
import 'package:step_tracer/presentation/viewmodels/today_viewmodel.dart';
import 'package:step_tracer/services/health_connect/health_connect_client.dart';

class _ShellFakeHealthClient implements HealthConnectStepClient {
  @override
  Future<HealthConnectAvailabilityStatus> checkAvailability() async =>
      HealthConnectAvailabilityStatus.available;

  @override
  Future<void> installHealthConnect() async {}

  @override
  Future<bool> hasStepReadPermission() async => false;

  @override
  Future<bool> requestStepReadPermission() async => false;

  @override
  Future<int> readTotalStepsInInterval({
    required DateTime startTime,
    required DateTime endTime,
  }) async => 0;

  @override
  Future<bool> hasAnyStepRecord({
    required DateTime startTime,
    required DateTime endTime,
  }) async => false;
}

void main() {
  test('AppTheme enables Material 3 for light and dark themes', () {
    expect(AppTheme.light.useMaterial3, isTrue);
    expect(AppTheme.light.brightness, Brightness.light);
    expect(AppTheme.dark.useMaterial3, isTrue);
    expect(AppTheme.dark.brightness, Brightness.dark);
  });

  testWidgets('StepTracerApp renders NavigationBar and switches all tabs', (
    WidgetTester tester,
  ) async {
    final dataSource = HealthConnectStepDataSource(
      client: _ShellFakeHealthClient(),
    );
    final viewModel = TodayViewModel(
      repository: HealthConnectStepRepository(dataSource: dataSource),
      accessGateway: dataSource,
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(StepTracerApp(todayViewModel: viewModel));
    await tester.pumpAndSettle();

    final navBar = find.byType(NavigationBar);
    expect(navBar, findsOneWidget);

    for (final label in const ['Today', 'History', 'Insights', 'Settings']) {
      expect(
        find.descendant(of: navBar, matching: find.text(label)),
        findsOneWidget,
      );
    }

    expect(find.byType(TodayScreen), findsOneWidget);

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('History')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HistoryScreen), findsOneWidget);

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('Insights')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InsightsScreen), findsOneWidget);

    await tester.tap(
      find.descendant(of: navBar, matching: find.text('Settings')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}
