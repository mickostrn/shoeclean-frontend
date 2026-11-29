import 'package:flutter/material.dart';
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

        return Scaffold(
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
                label: 'Pesanan',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.local_laundry_service),
                label: 'Layanan',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.person_outline),
                label: 'Profil',
              ),
              if (isAdmin)
                const BottomNavigationBarItem(
                  icon: Icon(Icons.admin_panel_settings),
                  label: 'Admin',
                ),
            ],
          ),
        );
      },
    );
  }
}
