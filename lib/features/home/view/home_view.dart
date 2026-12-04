import 'package:flutter/material.dart';

import '../../../core/widget/banner_ad_slot.dart';
import '../../machines/view/machines_view.dart';
import '../../machines/view/map_view.dart';
import '../../machines/view/nearby_view.dart';
import '../../settings/view/settings_view.dart';

/// Alt navigasyonu barındıran ana kabuk.
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  int _index = 0;

  static const List<Widget> _pages = <Widget>[
    MachinesView(),
    MapView(),
    NearbyView(),
    SettingsView(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      // Banner tek bir yerde duruyor: gezinme çubuğunun hemen üstünde, yani
      // her sekmenin en altında. Sekme başına ayrı reklam yüklenmiyor.
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[const BannerAdSlot(), _buildNavigationBar()],
      ),
    );
  }

  Widget _buildNavigationBar() {
    return NavigationBar(
      selectedIndex: _index,
      onDestinationSelected: (int i) => setState(() => _index = i),
      destinations: const <NavigationDestination>[
        NavigationDestination(
          icon: Icon(Icons.grid_view_outlined),
          selectedIcon: Icon(Icons.grid_view_rounded),
          label: 'Makineler',
        ),
        NavigationDestination(
          icon: Icon(Icons.map_outlined),
          selectedIcon: Icon(Icons.map),
          label: 'Harita',
        ),
        NavigationDestination(
          icon: Icon(Icons.near_me_outlined),
          selectedIcon: Icon(Icons.near_me),
          label: 'Yakınımda',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings),
          label: 'Ayarlar',
        ),
      ],
    );
  }
}
