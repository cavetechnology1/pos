import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_desktop/core/providers/providers.dart';
import 'package:pos_desktop/core/models/entities.dart';
import 'package:pos_desktop/core/l10n/app_localizations.dart';
import 'package:pos_desktop/core/services/auth_service.dart';

class UserManagementScreen extends ConsumerStatefulWidget {
  const UserManagementScreen({super.key});

  @override
  ConsumerState<UserManagementScreen> createState() =>
      _UserManagementScreenState();
}

class _UserManagementScreenState extends ConsumerState<UserManagementScreen> {
  List<UserEntity> _users = [];
  bool _loading = true;

  String _roleLabel(AppLocalizations t, String role) {
    switch (role) {
      case 'owner':
        return t.tr('adminRole');
      case 'manager':
        return t.tr('shopAdminRole');
      case 'cashier':
        return t.tr('cashier');
      default:
        return role;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final users = await ref.read(authServiceProvider).listUsers();
    if (mounted) {
      setState(() {
        _users = users;
        _loading = false;
      });
    }
  }

  void _showAddDialog() {
    final nameCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String role = 'cashier';
    final t = AppLocalizations.of(context);

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => AlertDialog(
                  title: Text(t.tr('addUser')),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          labelText: t.tr('fullName'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: userCtrl,
                        decoration: InputDecoration(
                          labelText: t.tr('username'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: passCtrl,
                        decoration: InputDecoration(
                          labelText: t.tr('password'),
                        ),
                        obscureText: true,
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: role,
                        decoration: InputDecoration(labelText: t.tr('role')),
                        items: [
                          DropdownMenuItem(
                            value: 'owner',
                            child: Text(t.tr('adminRole')),
                          ),
                          DropdownMenuItem(
                            value: 'manager',
                            child: Text(t.tr('shopAdminRole')),
                          ),
                          DropdownMenuItem(
                            value: 'cashier',
                            child: Text(t.tr('cashier')),
                          ),
                        ],
                        onChanged:
                            (v) => setDialogState(() => role = v ?? 'cashier'),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(t.tr('cancel')),
                    ),
                    FilledButton(
                      onPressed: () async {
                        await ref
                            .read(authServiceProvider)
                            .createUser(
                              username: userCtrl.text.trim(),
                              displayName: nameCtrl.text.trim(),
                              role: role,
                              password: passCtrl.text,
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                        _load();
                      },
                      child: Text(t.tr('create')),
                    ),
                  ],
                ),
          ),
    );
  }

  void _showEditDialog(UserEntity user) {
    final userCtrl = TextEditingController(text: user.username);
    final nameCtrl = TextEditingController(text: user.displayName);
    final passCtrl = TextEditingController();
    var role = user.role;
    var isActive = user.isActive;
    final t = AppLocalizations.of(context);

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => AlertDialog(
                  title: Text(t.tr('editUser')),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: userCtrl,
                        decoration: InputDecoration(
                          labelText: t.tr('username'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: nameCtrl,
                        decoration: InputDecoration(
                          labelText: t.tr('fullName'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: role,
                        decoration: InputDecoration(labelText: t.tr('role')),
                        items: [
                          DropdownMenuItem(
                            value: 'owner',
                            child: Text(t.tr('adminRole')),
                          ),
                          DropdownMenuItem(
                            value: 'manager',
                            child: Text(t.tr('shopAdminRole')),
                          ),
                          DropdownMenuItem(
                            value: 'cashier',
                            child: Text(t.tr('cashier')),
                          ),
                        ],
                        onChanged:
                            (v) => setDialogState(() => role = v ?? user.role),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: passCtrl,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: t.tr('newPasswordOptional'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        title: Text(t.tr('active')),
                        value: isActive,
                        contentPadding: EdgeInsets.zero,
                        onChanged: (v) => setDialogState(() => isActive = v),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(t.tr('cancel')),
                    ),
                    FilledButton(
                      onPressed: () async {
                        final nextUsername = userCtrl.text.trim();
                        final nextDisplayName = nameCtrl.text.trim();
                        final nextRole = role;
                        try {
                          await ref
                              .read(authServiceProvider)
                              .updateUser(
                                user.id,
                                username: nextUsername,
                                displayName: nextDisplayName,
                                role: nextRole,
                                isActive: isActive,
                              );
                        } catch (_) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(t.tr('usernameAlreadyExists')),
                              ),
                            );
                          }
                          return;
                        }
                        if (passCtrl.text.trim().isNotEmpty) {
                          await ref
                              .read(authServiceProvider)
                              .changePassword(user.id, passCtrl.text.trim());
                        }
                        final current = ref.read(currentUserProvider);
                        if (current != null && current.id == user.id) {
                          ref
                              .read(currentUserProvider.notifier)
                              .state = UserSession(
                            id: current.id,
                            username: nextUsername,
                            displayName: nextDisplayName,
                            role: nextRole,
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        _load();
                      },
                      child: Text(t.tr('save')),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _deleteUser(UserEntity user) async {
    final t = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('deleteUser')),
            content: Text(t.tr('deleteUserConfirm')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t.tr('delete')),
              ),
            ],
          ),
    );
    if (confirmed != true) return;

    final result = await ref.read(authServiceProvider).deleteUser(user.id);
    if (!mounted) return;

    final message = switch (result) {
      DeleteUserResult.deleted => t.tr('userDeleted'),
      DeleteUserResult.deactivated => t.tr('userDeactivatedDueToReferences'),
      DeleteUserResult.blockedLastOwner => t.tr('cannotDeleteLastOwner'),
    };

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final t = AppLocalizations.of(context);
    final currentUser = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.tr('userManagement'))),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: _showAddDialog,
        icon: const Icon(Icons.person_add),
        label: Text(t.tr('addUser')),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _users.length,
        itemBuilder: (_, i) {
          final u = _users[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Text(u.displayName[0].toUpperCase()),
              ),
              title: Text(u.displayName),
              subtitle: Text('@${u.username} • ${_roleLabel(t, u.role)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, size: 18),
                    tooltip: t.tr('edit'),
                    onPressed: () => _showEditDialog(u),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    tooltip: t.tr('delete'),
                    onPressed:
                        currentUser?.id == u.id ? null : () => _deleteUser(u),
                  ),
                  if (!u.isActive) Chip(label: Text(t.tr('disabled'))),
                  Switch(
                    value: u.isActive,
                    onChanged: (v) async {
                      await ref
                          .read(authServiceProvider)
                          .updateUser(u.id, isActive: v);
                      _load();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
