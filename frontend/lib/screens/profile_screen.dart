import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import '../widgets/common.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _edit(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final name = TextEditingController(text: auth.user?.name);
    final phone = TextEditingController(text: auth.user?.phone ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await auth.updateProfile(name: name.text.trim(), phone: phone.text.trim());
      if (context.mounted) showSnack(context, 'Profile updated');
    } catch (e) {
      if (context.mounted) showSnack(context, e.toString(), error: true);
    }
  }

  Future<void> _checkServer(BuildContext context) async {
    final ok = await ApiService.instance.health();
    if (context.mounted) {
      showSnack(context, ok ? '✅ Connected to ${ApiConfig.baseUrl}' : '❌ Server unreachable',
          error: !ok);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = context.watch<ThemeProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.primary,
                  child: Text(user?.initials ?? '?',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                        child: Text(user?.name ?? '',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                      ),
                      if (auth.isAdmin) ...[
                        const SizedBox(width: 6),
                        const TagChip('ADMIN', color: AppColors.primary),
                      ],
                    ]),
                    const SizedBox(height: 2),
                    Text(user?.email ?? '', style: TextStyle(color: Colors.grey.shade600)),
                    if ((user?.phone ?? '').isNotEmpty)
                      Text(user!.phone!, style: TextStyle(color: Colors.grey.shade600)),
                  ]),
                ),
                IconButton(onPressed: () => _edit(context), icon: const Icon(Icons.edit_outlined)),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(children: [
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text('Dark mode'),
                value: theme.isDark,
                onChanged: theme.toggle,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.dns_outlined),
                title: const Text('API server'),
                subtitle: Text(ApiConfig.baseUrl),
                trailing: const Icon(Icons.network_check),
                onTap: () => _checkServer(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('About FoodExpress'),
                subtitle: const Text('v1.0.0 • Flutter + Rust (Axum)'),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'FoodExpress',
                  applicationVersion: '1.0.0',
                  applicationIcon: const Icon(Icons.delivery_dining, color: AppColors.primary, size: 40),
                  children: const [
                    Text('A full-stack food ordering app built with a Flutter frontend '
                        'and a Rust REST API (Axum + SQLx + SQLite) with JWT authentication.'),
                  ],
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Log out', style: TextStyle(color: Colors.red)),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Log out?'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, true), child: const Text('Log out')),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  context.read<CartProvider>().clear();
                  await context.read<AuthProvider>().logout();
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
