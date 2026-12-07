import 'package:flutter/material.dart';
import 'package:step_tracer/core/theme/app_theme.dart';
import 'package:step_tracer/presentation/navigation/app_shell.dart';
import 'package:step_tracer/presentation/viewmodels/today_viewmodel.dart';

void main() {
  runApp(const StepTracerApp());
}

/// Root widget for the Step Tracer application.
class StepTracerApp extends StatelessWidget {
  const StepTracerApp({super.key, this.todayViewModel});

  final TodayViewModel? todayViewModel;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Step Tracer',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: AppShell(todayViewModel: todayViewModel),
    );
  }
}
