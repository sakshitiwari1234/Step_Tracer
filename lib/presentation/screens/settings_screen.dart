import 'package:flutter/material.dart';
import 'package:step_tracer/presentation/widgets/placeholder_destination_view.dart';

/// Placeholder screen for the Settings destination.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderDestinationView(
      icon: Icons.settings_outlined,
      title: 'Settings',
      description:
          'Step goals, data source status, and preferences will appear here.',
    );
  }
}
