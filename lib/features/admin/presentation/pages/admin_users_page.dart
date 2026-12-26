import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/error_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/confirmation_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../shared/models/user_role.dart';
import '../../data/repositories/admin_repository.dart';

class AdminUsersPage extends ConsumerStatefulWidget {
  const AdminUsersPage({super.key, this.initialRole});
  final String? initialRole;

  @override
  ConsumerState<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends ConsumerState<AdminUsersPage> {
  final _searchCtrl = TextEditingController();
  List<AdminUserSearchItem> _all = [];
  String? _roleFilter;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _roleFilter = widget.initialRole;
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref
          .read(adminRepositoryProvider)
          .fetchUsers(roleFilter: _roleFilter);
      if (mounted) setState(() => _all = items);
    } catch (e) {
      if (mounted) setState(() => _error = ErrorService.message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<AdminUserSearchItem> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _all;
    return _all.where((item) {
      final p = item.profile;
      return p.fullName.toLowerCase().contains(q) ||
          p.publicId.toLowerCase().contains(q) ||
          p.role.label.toLowerCase().contains(q) ||
          item.classNames.any((c) => c.toLowerCase().contains(q)) ||
          item.subjectNames.any((s) => s.toLowerCase().contains(q));
    }).toList();
  }

  Future<void> _toggleRole(AdminUserSearchItem item) async {
    final p = item.profile;
    if (p.role == UserRole.admin) return;
    final nextRole =
        p.role == UserRole.student ? UserRole.teacher : UserRole.student;

    final ok = await showConfirmationDialog(
      context,
      title: 'Change role to ${nextRole.label}',
      message:
          'Change ${p.fullName} (${p.publicId}) from ${p.role.label} to ${nextRole.label}? Existing ${p.role.label.toLowerCase()} class assignments will be cleared.',
      confirmLabel: 'Change role',
    );
    if (!ok) return;

    try {
      await ref.read(adminRepositoryProvider).changeUserRole(
            userId: p.id,
            newRole: nextRole.dbValue,
          );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    }
  }

  Future<void> _deactivateUser(AdminUserSearchItem item) async {
    final p = item.profile;
    if (p.role == UserRole.admin) return;
    final ok = await showConfirmationDialog(
      context,
      title: 'Deactivate account',
      message:
          'Deactivate ${p.fullName} (${p.publicId})? They will be removed from all classes and chats. (Beta note: permanent Auth user deletion requires a server-side Edge Function.)',
      confirmLabel: 'Deactivate',
      destructive: true,
    );
    if (!ok) return;

    try {
      await ref.read(adminRepositoryProvider).deactivateUser(p.id);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorService.message(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _roleFilter == 'student'
              ? 'Students'
              : _roleFilter == 'teacher'
                  ? 'Teachers'
                  : 'Users',
          style: AppTypography.sectionTitle.copyWith(fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenHorizontal,
              8,
              AppSpacing.screenHorizontal,
              8,
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  style: AppTypography.body,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Search by name, ID, role, class, or subject',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      selected: _roleFilter == null,
                      onTap: () {
                        setState(() => _roleFilter = null);
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Students',
                      selected: _roleFilter == 'student',
                      onTap: () {
                        setState(() => _roleFilter = 'student');
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Teachers',
                      selected: _roleFilter == 'teacher',
                      onTap: () {
                        setState(() => _roleFilter = 'teacher');
                        _load();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const UserListSkeleton()
                : _error != null
                    ? EmptyState(
                        icon: Icons.wifi_off_rounded,
                        title: 'Could not load users',
                        subtitle: _error,
                        actionLabel: 'Retry',
                        onAction: _load,
                      )
                    : items.isEmpty
                        ? const EmptyState(
                            icon: Icons.person_search_rounded,
                            title: 'No matching users',
                            subtitle: 'Try another search term or filter.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(
                              AppSpacing.screenHorizontal,
                            ),
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final item = items[i];
                              final p = item.profile;
                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    AppAvatar(
                                      name: p.fullName,
                                      imageUrl: p.avatarUrl,
                                      radius: 22,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${p.fullName} · ${p.publicId}',
                                            style: AppTypography.sectionTitle,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${p.role.label}${p.phoneE164 != null ? ' · ${p.phoneE164}' : ''}',
                                            style: AppTypography.caption,
                                          ),
                                          if (item.subjectNames.isNotEmpty)
                                            Text(
                                              item.subjectNames.join(', '),
                                              style: AppTypography.caption
                                                  .copyWith(
                                                color: AppColors.greenLight,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (p.role != UserRole.admin) ...[
                                      IconButton(
                                        tooltip: p.role == UserRole.student
                                            ? 'Make teacher'
                                            : 'Make student',
                                        icon: const Icon(
                                          Icons.swap_horiz_rounded,
                                          color: AppColors.greenLight,
                                        ),
                                        onPressed: () => _toggleRole(item),
                                      ),
                                      IconButton(
                                        tooltip: 'Deactivate account',
                                        icon: const Icon(
                                          Icons.person_off_outlined,
                                          color: AppColors.redLight,
                                        ),
                                        onPressed: () => _deactivateUser(item),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.greenTint : AppColors.surfaceElevated,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            color: selected ? AppColors.greenLight : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
