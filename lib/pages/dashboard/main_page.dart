import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shoeclean/pages/dashboard/order/order_list_page.dart';
import 'package:shoeclean/pages/dashboard/service_page.dart';
import 'package:shoeclean/pages/dashboard/profile_page.dart';
import 'package:shoeclean/pages/admin/admin_page.dart';
import 'package:shoeclean/services/api.dart';

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  late final Future<String?> _roleFuture = ApiService.getRole();
  int _selectedIndex = 0;

  Future<void> _onBack() async {
    if (_selectedIndex != 0) {
      setState(() => _selectedIndex = 0);
      return;
    }
    final exit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exit App'),
        content: const Text('Are you sure you want to exit Shoeclean?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF8B0000),
            ),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    if (exit == true) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _roleFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFF8B0000)),
            ),
          );
        }

        final role = snapshot.data ?? 'kasir';
        final isAdmin = role == 'admin';

        final pages = <Widget>[
          const OrderListPage(),
          const ServicePage(),
          const ProfilePage(),
          if (isAdmin) const AdminPage(),
        ];

        final safeIndex = _selectedIndex >= pages.length ? 0 : _selectedIndex;

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _onBack();
          },
          child: Scaffold(
            body: pages[safeIndex],
            bottomNavigationBar: BottomNavigationBar(
              currentIndex: safeIndex,
              onTap: (index) => setState(() => _selectedIndex = index),
              type: BottomNavigationBarType.fixed,
              selectedItemColor: const Color(0xFF8B0000),
              unselectedItemColor: Colors.grey,
              items: [
                const BottomNavigationBarItem(
                  icon: Icon(Icons.receipt_long),
                  label: 'Orders',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.local_laundry_service),
                  label: 'Services',
                ),
                const BottomNavigationBarItem(
                  icon: Icon(Icons.person_outline),
                  label: 'Profile',
                ),
                if (isAdmin)
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.admin_panel_settings),
                    label: 'Admin',
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
