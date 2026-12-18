import 'package:flutter/material.dart';
import 'dosen_home_screen.dart';
import 'riwayat_screen.dart';
import 'rekap_bulanan_screen.dart';
import 'dosen_profil_screen.dart';

class DosenMainShell extends StatefulWidget {
  final int initialIndex;

  const DosenMainShell({
    super.key,
    this.initialIndex = 0,
  });

  @override
  State<DosenMainShell> createState() => _DosenMainShellState();
}

class _DosenMainShellState extends State<DosenMainShell> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  Widget build(BuildContext context) {
    const screens = [
      DosenHomeScreen(),
      RiwayatScreen(),
      RekapBulananScreen(),
      DosenProfilScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Rekap',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
