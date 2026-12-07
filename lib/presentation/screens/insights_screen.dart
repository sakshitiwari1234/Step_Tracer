import 'package:flutter/material.dart';
import 'package:step_tracer/presentation/widgets/placeholder_destination_view.dart';

/// Placeholder screen for the Insights destination.
class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderDestinationView(
      icon: Icons.insights_outlined,
      title: 'Insights',
      description: 'Local walking trends and summaries will appear here.',
    );
  }
}

