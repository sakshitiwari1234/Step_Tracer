import 'package:flutter/material.dart';
import 'package:step_tracer/data/datasources/health_connect_step_datasource.dart';
import 'package:step_tracer/data/repositories/health_connect_step_repository.dart';
import 'package:step_tracer/presentation/screens/history_screen.dart';
import 'package:step_tracer/presentation/screens/insights_screen.dart';
import 'package:step_tracer/presentation/screens/settings_screen.dart';
import 'package:step_tracer/presentation/screens/today_screen.dart';
import 'package:step_tracer/presentation/viewmodels/today_viewmodel.dart';
import 'package:step_tracer/services/health_connect/health_connect_client.dart';

/// Top-level Material 3 navigation shell for Step Tracer.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.todayViewModel});

  final TodayViewModel? todayViewModel;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  late final TodayViewModel _todayViewModel;
  late final bool _ownsTodayViewModel;
  late final List<_DestinationConfig> _destinations;

  @override
  void initState() {
    super.initState();
    if (widget.todayViewModel != null) {
      _todayViewModel = widget.todayViewModel!;
      _ownsTodayViewModel = false;
    } else {
      final client = PluginHealthConnectStepClient();
      final dataSource = HealthConnectStepDataSource(client: client);
      final repository = HealthConnectStepRepository(dataSource: dataSource);
      _todayViewModel = TodayViewModel(
        repository: repository,
        accessGateway: dataSource,
      );
      _ownsTodayViewModel = true;
    }

    _destinations = [
      _DestinationConfig(
        label: 'Today',
        icon: Icons.today_outlined,
        selectedIcon: Icons.today,
        screen: TodayScreen(viewModel: _todayViewModel),
      ),
      const _DestinationConfig(
        label: 'History',
        icon: Icons.history_outlined,
        selectedIcon: Icons.history,
        screen: HistoryScreen(),
      ),
      const _DestinationConfig(
        label: 'Insights',
        icon: Icons.insights_outlined,
        selectedIcon: Icons.insights,
        screen: InsightsScreen(),
      ),
      const _DestinationConfig(
        label: 'Settings',
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings,
        screen: SettingsScreen(),
      ),
    ];
  }

  @override
  void dispose() {
    if (_ownsTodayViewModel) {
      _todayViewModel.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _destinations[_selectedIndex];

    return Scaffold(
      appBar: AppBar(title: Text(current.label)),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: _destinations.map((d) => d.screen).toList(growable: false),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: _destinations
            .map(
              (destination) => NavigationDestination(
                icon: Icon(destination.icon),
                selectedIcon: Icon(destination.selectedIcon),
                label: destination.label,
              ),
            )
            .toList(growable: false),
      ),
    );
  }
}

class _DestinationConfig {
  const _DestinationConfig({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.screen,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget screen;
}
