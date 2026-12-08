import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/app_user.dart';
import '../../state/app_state.dart';
import '../auth/auth_screens.dart';

class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'My profile',
    icon: const Icon(Icons.account_circle_outlined),
    onPressed: () => Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    ),
  );
}

/// Identity fields are administered by the school, not editable by users.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.user;
    final colors = Theme.of(context).colorScheme;
    final role = switch (user?.role) {
      UserRole.student => 'Student',
      UserRole.instructor => 'Instructor',
      UserRole.admin => 'Administrator',
      null => 'Signed out',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (user != null) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 32,
                            backgroundColor: colors.primaryContainer,
                            foregroundColor: colors.onPrimaryContainer,
                            child: ExcludeSemantics(child: Text(user.initials)),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            user.name,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(role),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.badge_outlined),
                          title: const Text('Account role'),
                          subtitle: Text(role),
                        ),
                        ListTile(
                          leading: const Icon(Icons.school_outlined),
                          title: const Text('Department'),
                          subtitle: Text(user.department.isEmpty
                              ? 'Not assigned' : user.department),
                        ),
                        const ListTile(
                          leading: Icon(Icons.lock_outline),
                          title: Text('Administrator-managed account'),
                          subtitle: Text('Contact your administrator to update your identity or department.'),
                        ),
                        ListTile(
                          leading: const Icon(Icons.password_outlined),
                          title: const Text('Reset password'),
                          subtitle: const Text('Request a reset link for your account.'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(builder: (_) => const PasswordResetScreen(
                              email: '', returnLabel: 'Back to profile',
                            )),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      for (final option in AppAppearance.values)
                        ListTile(
                          key: ValueKey('appearance-${option.name}'),
                          leading: Icon(switch (option) {
                            AppAppearance.system => Icons.settings_brightness,
                            AppAppearance.light => Icons.light_mode_outlined,
                            AppAppearance.dark => Icons.dark_mode_outlined,
                          }),
                          title: Text(switch (option) {
                            AppAppearance.system => 'System default',
                            AppAppearance.light => 'Light mode',
                            AppAppearance.dark => 'Dark mode',
                          }),
                          selected: state.appearance == option,
                          trailing: state.appearance == option
                              ? const Icon(Icons.check_circle_outline, semanticLabel: 'Selected')
                              : null,
                          onTap: () => state.setAppearance(option),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Text(
                          'Your choice applies until the app is fully restarted.',
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
