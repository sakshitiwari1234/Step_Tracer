import 'package:flutter/material.dart';
import 'package:step_tracer/presentation/widgets/placeholder_destination_view.dart';

/// Placeholder screen for the History destination.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderDestinationView(
      icon: Icons.history_outlined,
      title: 'History',
      description: 'Past daily step records will appear here.',
    );
  }
}

