import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

import '../profile/profile_screen.dart';

class MapsScreen extends StatefulWidget {
  const MapsScreen({super.key});

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  LatLng? _currentLatLng;
  bool _loading = true;
  final Set<Marker> _markers = {};
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
    }

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    _currentLatLng = LatLng(position.latitude, position.longitude);

    _markers.add(
      Marker(
        markerId: const MarkerId("me"),
        position: _currentLatLng!,
        infoWindow: const InfoWindow(title: "You are here"),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          BitmapDescriptor.hueAzure,
        ),
      ),
    );

    setState(() => _loading = false);
  }

  void _addTestMarker() {
    if (_currentLatLng == null) return;

    final marker = Marker(
      markerId: MarkerId(DateTime.now().toString()),
      position: LatLng(
        _currentLatLng!.latitude + 0.001,
        _currentLatLng!.longitude + 0.001,
      ),
      infoWindow: const InfoWindow(title: "Lost Item"),
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
    );

    setState(() => _markers.add(marker));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    if (_loading || _currentLatLng == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          _buildGoogleMap(isDark),
          _buildFloatingHeader(colorScheme),
          _buildDraggableSheet(theme, colorScheme),
        ],
      ),

      // Bottom Navigation
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        backgroundColor: colorScheme.surface.withOpacity(0.95),
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: colorScheme.onSurface.withOpacity(0.6),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.map_outlined),
            activeIcon: Icon(Icons.map),
            label: "Explore",
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2_outlined),
            activeIcon: Icon(Icons.inventory_2),
            label: "Items",
          ),
        ],
      ),
    );
  }

  // ---------------- MAP ----------------
  Widget _buildGoogleMap(bool isDark) {
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: _currentLatLng!,
        zoom: 15,
      ),
      myLocationEnabled: true,
      zoomControlsEnabled: false,
      compassEnabled: false,
      markers: _markers,
      padding: const EdgeInsets.only(bottom: 260),
      onMapCreated: (controller) {
        _controller.complete(controller);
        controller.setMapStyle(isDark ? _darkMapStyle : _lightMapStyle);
      },
    );
  }

  // ---------------- FLOATING HEADER ----------------
  Widget _buildFloatingHeader(ColorScheme colorScheme) {
    return Positioned(
      top: 60,
      left: 20,
      right: 20,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [

          // ---------------- LEFT: APP LOGO + NAME ----------------
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: colorScheme.surface.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/app_logo.png',
                      height: 28,
                      width: 28,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Loco',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ---------------- RIGHT: VERTICAL ACTIONS ----------------
          Column(
            children: [
              _glassButton(
                icon: Icons.add,
                onTap: _addTestMarker,
                color: colorScheme.primary,
                iconColor: Colors.white,
              ),
              const SizedBox(height: 12),

              _glassButton(
                icon: Icons.settings,
                onTap: () {
                  // TODO: Open Settings
                },
                color: colorScheme.surface,
                iconColor: colorScheme.onSurface,
              ),
              const SizedBox(height: 12),

              _glassButton(
                icon: Icons.person,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ParentProfileScreen(),
                    ),
                  );

                },
                color: colorScheme.surface,
                iconColor: colorScheme.onSurface,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _glassButton({
    required IconData icon,
    required VoidCallback onTap,
    required Color color,
    required Color iconColor,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 50,
            width: 50,
            decoration: BoxDecoration(
              color: color.withOpacity(0.85),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconColor),
          ),
        ),
      ),
    );
  }

  // ---------------- BOTTOM SHEET ----------------
  Widget _buildDraggableSheet(
      ThemeData theme, ColorScheme colorScheme) {
    return DraggableScrollableSheet(
      initialChildSize: 0.4,
      minChildSize: 0.15,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(24),
            ),
          ),
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),

              // Search
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: "Search...",
                      filled: true,
                      fillColor:
                      colorScheme.surfaceVariant.withOpacity(0.4),
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              ),

              SliverList(
                delegate: SliverChildBuilderDelegate(
                      (context, index) {
                    return _selectedIndex == 0
                        ? _personTile(index, theme)
                        : _itemTile(index, theme);
                  },
                  childCount: 5,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _personTile(int index, ThemeData theme) {
    final cs = theme.colorScheme;
    return ListTile(
      leading: const CircleAvatar(
        backgroundImage: NetworkImage("https://i.pravatar.cc/150"),
      ),
      title: Text(
        "Friend ${index + 1}",
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: Text(
        "2 km away",
        style: theme.textTheme.bodySmall,
      ),
      trailing: Icon(Icons.directions, color: cs.primary),
    );
  }

  Widget _itemTile(int index, ThemeData theme) {
    final cs = theme.colorScheme;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cs.primary.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.headphones, color: cs.primary),
      ),
      title: Text(
        "Item ${index + 1}",
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.bold,
        ),
      ),
      subtitle: const Text("Seen recently"),
      trailing: const Icon(Icons.battery_5_bar, color: Colors.green),
    );
  }
}

/* ---------------- MAP STYLES ---------------- */

const String _darkMapStyle = '''
[
  { "elementType": "geometry", "stylers": [{ "color": "#212121" }] },
  { "elementType": "labels.text.fill", "stylers": [{ "color": "#757575" }] },
  { "elementType": "labels.text.stroke", "stylers": [{ "color": "#212121" }] },
  { "featureType": "road", "elementType": "geometry", "stylers": [{ "color": "#2c2c2c" }] },
  { "featureType": "water", "elementType": "geometry", "stylers": [{ "color": "#000000" }] }
]
''';

const String _lightMapStyle = '''
[
  { "elementType": "geometry", "stylers": [{ "color": "#f5f5f5" }] },
  { "featureType": "road", "elementType": "geometry", "stylers": [{ "color": "#ffffff" }] },
  { "featureType": "water", "elementType": "geometry", "stylers": [{ "color": "#c9e6ff" }] }
]
''';
