import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/admin/presentation/pages/admin_enrollment_page.dart';
import '../../features/admin/presentation/pages/admin_schedules_page.dart';
import '../../features/admin/presentation/pages/admin_subjects_page.dart';
import '../../features/admin/presentation/pages/admin_users_page.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/home/presentation/pages/role_shell_page.dart';
import '../../features/messages/presentation/pages/chat_detail_page.dart';
import '../../shared/models/user_role.dart';
import 'route_names.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final session = ref.watch(authSessionProvider);

  return GoRouter(
    initialLocation: RouteNames.login,
    redirect: (context, state) {
      if (session.isLoading) return null;

      final loggedIn = session.isAuthenticated;
      final loc = state.matchedLocation;
      final isAuthRoute = loc == RouteNames.login ||
          loc == RouteNames.register ||
          loc == RouteNames.forgotPassword;

      if (!loggedIn && !isAuthRoute) {
        return RouteNames.login;
      }
      if (loggedIn && isAuthRoute) {
        return RouteNames.app;
      }
      if (loggedIn && loc.startsWith('/admin')) {
        if (session.profile?.role != UserRole.admin) {
          return RouteNames.app;
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: RouteNames.login,
        builder: (_, __) => const LoginPage(),
      ),
      GoRoute(
        path: RouteNames.register,
        builder: (_, __) => const RegisterPage(),
      ),
      GoRoute(
        path: RouteNames.forgotPassword,
        builder: (_, __) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: RouteNames.app,
        builder: (_, __) => const RoleShellPage(),
      ),
      GoRoute(
        path: '${RouteNames.chatDetail}/:groupId',
        builder: (_, state) => ChatDetailPage(
          groupId: state.pathParameters['groupId'] ?? '',
        ),
      ),
      GoRoute(
        path: RouteNames.adminSubjects,
        builder: (_, __) => const AdminSubjectsPage(),
      ),
      GoRoute(
        path: RouteNames.adminSchedules,
        builder: (_, __) => const AdminSchedulesPage(),
      ),
      GoRoute(
        path: RouteNames.adminUsers,
        builder: (_, state) => AdminUsersPage(
          initialRole: state.uri.queryParameters['role'],
        ),
      ),
      GoRoute(
        path: RouteNames.adminEnrollment,
        builder: (_, __) => const AdminEnrollmentPage(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('Route not found: ${state.matchedLocation}'),
      ),
    ),
  );
});
