import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/models/auth_models.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/profile/screens/change_password_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/profile/screens/register_sede_screen.dart';
import '../../features/attendance/screens/attendance_screen.dart';
import '../../features/incidents/screens/incidents_screen.dart';
import '../../features/incidents/screens/incident_detail_screen.dart';
import '../../features/incidents/screens/incident_form_screen.dart';
import '../../features/incidents/screens/incident_edit_screen.dart';
import '../../features/incidents/screens/assigned_incidents_screen.dart';
import '../../features/incidents/screens/assigned_incident_detail_screen.dart';
import '../../shared/widgets/home_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = RouterNotifier(ref);
  return GoRouter(
    refreshListenable: notifier,
    redirect: notifier.redirect,
    initialLocation: '/login',
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/attendance',
                builder: (context, state) => const AttendanceScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/incidents',
                builder: (context, state) => const IncidentsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/change-password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/register-sede',
        builder: (context, state) => const RegisterSedeScreen(),
      ),
      GoRoute(
        path: '/incident/form',
        builder: (context, state) => const IncidentFormScreen(),
      ),
      GoRoute(
        path: '/incident/:id',
        builder: (context, state) =>
            IncidentDetailScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/incident/:id/edit',
        builder: (context, state) =>
            IncidentEditScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/assigned-incidents',
        builder: (context, state) => const AssignedIncidentsScreen(),
      ),
      GoRoute(
        path: '/assigned-incidents/:id',
        builder: (context, state) =>
            AssignedIncidentDetailScreen(id: state.pathParameters['id']!),
      ),
    ],
  );
});

class RouterNotifier extends ChangeNotifier {
  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(authNotifierProvider, (prev, next) => notifyListeners());
  }

  final Ref _ref;

  String? redirect(BuildContext context, GoRouterState state) {
    final auth = _ref.read(authNotifierProvider);
    if (auth.isLoading) return null;

    final onLogin = state.matchedLocation == '/login';

    if (!auth.isAuthenticated) return onLogin ? null : '/login';
    if (onLogin) return '/home/attendance';

    return null;
  }
}
