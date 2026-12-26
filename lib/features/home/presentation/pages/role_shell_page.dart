import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/app_bottom_nav.dart';
import '../../../../shared/models/user_role.dart';
import '../../../admin/presentation/pages/admin_check_page.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../messages/presentation/pages/messages_list_page.dart';
import '../../../messages/presentation/providers/messages_provider.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../subjects/presentation/pages/subjects_page.dart';
import 'home_page.dart';

class RoleShellPage extends ConsumerStatefulWidget {
  const RoleShellPage({super.key});

  @override
  ConsumerState<RoleShellPage> createState() => _RoleShellPageState();
}

class _RoleShellPageState extends ConsumerState<RoleShellPage> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authSessionProvider).profile;
    final role = profile?.role ?? UserRole.student;
    final unreadCount = ref.watch(totalUnreadMessagesProvider);

    final isAdmin = role == UserRole.admin;

    final pages = <Widget>[
      HomePage(
        onSwitchTab: (index) => setState(() => _tabIndex = index),
      ),
      if (isAdmin) const AdminCheckPage() else const SubjectsPage(),
      const MessagesListPage(),
      const ProfilePage(),
    ];

    final navItems = <AppBottomNavItem>[
      const AppBottomNavItem(
        label: 'Home',
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
      ),
      if (isAdmin)
        const AppBottomNavItem(
          label: 'Check',
          icon: Icons.analytics_outlined,
          activeIcon: Icons.analytics_rounded,
        )
      else
        const AppBottomNavItem(
          label: 'Subjects',
          icon: Icons.menu_book_outlined,
          activeIcon: Icons.menu_book_rounded,
        ),
      AppBottomNavItem(
        label: 'Message',
        icon: Icons.chat_bubble_outline_rounded,
        activeIcon: Icons.chat_bubble_rounded,
        badgeCount: unreadCount,
      ),
      const AppBottomNavItem(
        label: 'Profile',
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _tabIndex,
        children: pages,
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _tabIndex,
        items: navItems,
        onTap: (i) => setState(() => _tabIndex = i),
      ),
    );
  }
}
