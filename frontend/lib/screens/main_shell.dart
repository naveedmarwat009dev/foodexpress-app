import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'admin/admin_dashboard_screen.dart';
import 'favorites_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';

/// Bottom-navigation shell. Admins get an extra "Admin" tab.
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  // Bumped to force tabs to refresh when re-selected.
  final _refreshKeys = List.generate(5, (_) => UniqueKey());

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().isAdmin;

    final pages = <Widget>[
      HomeScreen(key: _refreshKeys[0]),
      FavoritesScreen(key: _refreshKeys[1]),
      OrdersScreen(key: _refreshKeys[2]),
      ProfileScreen(key: _refreshKeys[3]),
      if (isAdmin) AdminDashboardScreen(key: _refreshKeys[4]),
    ];
    final destinations = <NavigationDestination>[
      const NavigationDestination(
          icon: Icon(Icons.restaurant_menu_outlined),
          selectedIcon: Icon(Icons.restaurant_menu),
          label: 'Menu'),
      const NavigationDestination(
          icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'Favorites'),
      const NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long),
          label: 'Orders'),
      const NavigationDestination(
          icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
      if (isAdmin)
        const NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: Icon(Icons.admin_panel_settings),
            label: 'Admin'),
    ];
    final index = _index.clamp(0, pages.length - 1);

    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() {
          // Favorites & Orders reload each time they are opened.
          if (i == 1 || i == 2 || i == 4) _refreshKeys[i] = UniqueKey();
          _index = i;
        }),
        destinations: destinations,
      ),
    );
  }
}
