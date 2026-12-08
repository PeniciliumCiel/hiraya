import 'package:flutter/material.dart';

/// Keeps the selected tab and its state while adapting navigation to the window.
class AdaptiveHomeScaffold extends StatelessWidget {
  const AdaptiveHomeScaffold({
    super.key,
    required this.appBar,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    required this.body,
  });

  final PreferredSizeWidget appBar;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;
  final Widget body;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900 && constraints.maxHeight >= 600;
      final compactLabels = constraints.maxWidth < 360 ||
          MediaQuery.textScalerOf(context).scale(14) > 18;
      return Scaffold(
        appBar: appBar,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide) ...[
              NavigationRail(
                selectedIndex: selectedIndex,
                onDestinationSelected: onDestinationSelected,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final destination in destinations)
                    NavigationRailDestination(
                      icon: destination.icon,
                      selectedIcon: destination.selectedIcon,
                      label: Text(destination.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(
              key: const ValueKey('home-content'),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: body,
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: wide ? null : NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          labelBehavior: compactLabels
              ? NavigationDestinationLabelBehavior.onlyShowSelected
              : NavigationDestinationLabelBehavior.alwaysShow,
          destinations: destinations,
        ),
      );
    },
  );
}
