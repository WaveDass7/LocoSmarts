import 'dart:async';
import 'dart:ui';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MapsScreen extends StatefulWidget {
  const MapsScreen({super.key});

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  // ---------------- VARIABLES ----------------
  final Completer<GoogleMapController> _controller = Completer();
  LatLng? _currentLatLng;
  bool _loading = true;
  String? _userId;
  BitmapDescriptor? _deviceMarkerIcon;


  // Scanning & Connection
  bool _isScanning = false;
  bool _isConnecting = false;
  BluetoothDevice? _connectedDevice;
  List<ScanResult> _scanResults = [];

  // Throttle saves to avoid spamming Firestore
  final Map<String, DateTime> _lastSaveTime = {};

  // Radar / Proximity
  Timer? _rssiTimer;
  int _currentRssi = -100;

  // Map & Navigation
  final Set<Marker> _markers = {};
  int _selectedIndex = 0;

  // Streams
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;
  StreamSubscription<QuerySnapshot>? _firestoreSubscription;
  late final DraggableScrollableController _sheetController;


  CollectionReference? _devicesRef;

  @override
  void initState() {
    super.initState();
    _sheetController = DraggableScrollableController();
    _loadDeviceMarker();
    _initializeUserAndLocation();
  }

  Future<BitmapDescriptor> _resizeMarker(String assetPath, int width) async {
    final byteData = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(
      byteData.buffer.asUint8List(),
      targetWidth: width,
    );
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.fromBytes(data!.buffer.asUint8List());
  }

  Future<void> _loadDeviceMarker() async {
    _deviceMarkerIcon = await _resizeMarker(
      "assets/images/shoemarker.png",
      150, // 👈 PERFECT size (AirTag-like)
    );
  }


  @override
  void dispose() {
    _stopRssiTimer();
    _sheetController.dispose();
    _scanSubscription?.cancel();
    _connectionSubscription?.cancel();
    _firestoreSubscription?.cancel();
    _connectedDevice?.disconnect();
    super.dispose();
  }

  // ---------------- INIT ----------------
  Future<void> _initializeUserAndLocation() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userId = user.uid;
      _devicesRef = FirebaseFirestore.instance
          .collection('Users')
          .doc(_userId)
          .collection('devices');
      _listenToSavedDevices();
    }
    await _getCurrentLocation();
    // Start "Fast Pair" scanning immediately
    _startTagScan(isAuto: true);
  }

  Future<void> _getCurrentLocation() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      permission = await Geolocator.requestPermission();
    }
    final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    if (mounted) {
      setState(() {
        _currentLatLng = LatLng(position.latitude, position.longitude);
        _loading = false;
        _updateMeMarker();
      });
    }
  }

  void _listenToSavedDevices() {
    if (_devicesRef == null) return;
    _firestoreSubscription = _devicesRef!.snapshots().listen((snapshot) {
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final lat = data['lastLat'] as double?;
        final lng = data['lastLng'] as double?;
        final name = data['name'] ?? 'Boat Tag';
        if (lat != null && lng != null) {
          _addMapMarker(doc.id, name, LatLng(lat, lng));
        }
      }
    });
  }

  void _updateMeMarker() {
    _markers.removeWhere((m) => m.markerId.value == 'me');
    _markers.add(
      Marker(
        markerId: const MarkerId("me"),
        position: _currentLatLng!,
        zIndex: 2,
        infoWindow: const InfoWindow(title: "You are here"),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      ),
    );
  }

  // ---------------- "FAST PAIR" SCANNING ----------------

  Future<void> _startTagScan({bool isAuto = false}) async {
    // 1. Ensure Permissions are granted before scanning
    if (Platform.isAndroid) {
      Map<Permission, PermissionStatus> statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.location,
      ].request();

      if (statuses[Permission.bluetoothScan] != PermissionStatus.granted) return;
    }

    setState(() {
      _isScanning = true;
      if (!isAuto) _scanResults.clear();
    });

    try {
      // CRITICAL: Low Latency = "Fast Pair" speed
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 15),
        androidUsesFineLocation: true,
        // This makes the radio scan aggressively
        androidScanMode: AndroidScanMode.lowLatency,
      );
    } catch (e) {
      debugPrint("Scan Error: $e");
    }

    _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
      final namedDevices = results.where((r) => r.device.platformName.isNotEmpty).toList();
      // Sort by strongest signal (closest device)
      namedDevices.sort((a, b) => b.rssi.compareTo(a.rssi));

      if (mounted) setState(() => _scanResults = namedDevices);

      // --- FAST PAIR LOGIC ---
      for (var r in namedDevices) {
        String name = r.device.platformName.toLowerCase();

        // Target your specific device keywords
        if (name.contains("boat") || name.contains("tag") || name.contains("tracker")) {

          // 1. Immediately save location (Passive Tracking)
          if (_currentLatLng != null) {
            _throttleAndSaveLocation(r.device);
          }

          // 2. If it is VERY close and we aren't connected, Auto-Connect
          // RSSI > -60 means the device is roughly within 1-2 meters
          if (r.rssi > -60 && _connectedDevice == null && !_isConnecting) {
            _attemptFastPair(r.device);
          }
        }
      }
    });

    Future.delayed(const Duration(seconds: 15), () {
      if (mounted) {
        setState(() => _isScanning = false);
        FlutterBluePlus.stopScan();
      }
    });
  }

  // Visual "Fast Pair" style connection
  Future<void> _attemptFastPair(BluetoothDevice device) async {
    // Stop scanning to allow stable connection
    FlutterBluePlus.stopScan();

    // Show a "Fast Pair" style snackbar
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.bluetooth_connected, color: Colors.white),
              const SizedBox(width: 10),
              Text("Found ${device.platformName}! Connecting..."),
            ],
          ),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        )
    );

    await _connectToDevice(device);
  }

  void _throttleAndSaveLocation(BluetoothDevice device) {
    final now = DateTime.now();
    final lastSave = _lastSaveTime[device.remoteId.str];
    // Save every 2 minutes if detected
    if (lastSave == null || now.difference(lastSave).inMinutes > 2) {
      _saveDeviceLocationToFirestore(device);
      _lastSaveTime[device.remoteId.str] = now;
    }
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    if (_connectedDevice == device) return;

    setState(() {
      _isConnecting = true;
    });

    try {
      await device.connect(autoConnect: false);
      setState(() {
        _connectedDevice = device;
        _isConnecting = false;
        // Open the sheet to show radar immediately
        _selectedIndex = 0;
      });

      _startRssiTimer(device);
      await _saveDeviceLocationToFirestore(device);

      _connectionSubscription = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          if (mounted) {
            _stopRssiTimer();
            setState(() => _connectedDevice = null);
          }
        }
      });

    } catch (e) {
      setState(() => _isConnecting = false);
      debugPrint("Connection failed: $e");
    }
  }

  // ---------------- FIRESTORE & MAPS ----------------

  Future<void> _saveDeviceLocationToFirestore(BluetoothDevice device) async {
    if (_currentLatLng == null || _devicesRef == null) return;
    final docId = device.remoteId.str;

    final docSnap = await _devicesRef!.doc(docId).get();
    String deviceName = device.platformName.isEmpty ? 'Boat Tag' : device.platformName;

    if (docSnap.exists) {
      final data = docSnap.data() as Map<String, dynamic>;
      if (data.containsKey('name')) deviceName = data['name'];
    }

    final data = {
      'id': docId,
      'name': deviceName,
      'lastLat': _currentLatLng!.latitude,
      'lastLng': _currentLatLng!.longitude,
      'lastSeen': FieldValue.serverTimestamp(),
      'type': 'boat_tag',
    };

    await _devicesRef!.doc(docId).set(data, SetOptions(merge: true));
    // Provide instant visual feedback on map
    _addMapMarker(docId, deviceName, _currentLatLng!);
  }

  Future<void> _updateDeviceName(String docId, String newName) async {
    if (_devicesRef == null) return;
    await _devicesRef!.doc(docId).update({'name': newName});
  }

  void _addMapMarker(String id, String title, LatLng pos) {
    if (!mounted) return;
    setState(() {
      _markers.add(
        Marker(
          markerId: MarkerId(id),
          position: pos,
          infoWindow: InfoWindow(title: title, snippet: "Last seen here"),
          icon: _deviceMarkerIcon ?? BitmapDescriptor.defaultMarker,

        ),
      );
    });
  }

  // ---------------- REST OF THE UI (Radar, Sheet, Map) ----------------
  // (Paste your existing Radar, DraggableSheet, and Map UI code here)
  // Ensure _startRssiTimer, _stopRssiTimer, _disconnectDevice are kept.

  void _startRssiTimer(BluetoothDevice device) {
    _rssiTimer?.cancel();
    _rssiTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      try {
        final rssi = await device.readRssi();
        if (mounted) setState(() => _currentRssi = rssi);
      } catch (e) {}
    });
  }

  void _stopRssiTimer() {
    _rssiTimer?.cancel();
    _rssiTimer = null;
  }

  Future<void> _disconnectDevice() async {
    await _connectedDevice?.disconnect();
    _stopRssiTimer();
    setState(() => _connectedDevice = null);
  }

  // UI Builders (Map, Floating Header, Draggable Sheet) remain exactly as your previous working version.
  @override
  Widget build(BuildContext context) {
    // ... (Your standard build method)
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    if (_loading || _currentLatLng == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) {
          setState(() => _selectedIndex = i);

          _sheetController.animateTo(
            i == 1 ? 0.9 : 0.45,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
          );
        },
        // ... rest of navbar
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.map_outlined), label: "Explore"),
          BottomNavigationBarItem(icon: Icon(Icons.inventory_2_outlined), label: "My Items"),
        ],
      ),
    );
  }
  Widget _buildGoogleMap(bool isDark) {
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: _currentLatLng!, zoom: 17),
      myLocationEnabled: true,
      zoomControlsEnabled: false,
      compassEnabled: false,
      markers: _markers,
      padding: const EdgeInsets.only(bottom: 300),
      onMapCreated: (controller) {
        _controller.complete(controller);
        controller.setMapStyle(isDark ? _darkMapStyle : _lightMapStyle);
      },
    );
  }

  Widget _buildFloatingHeader(ColorScheme colorScheme) {
    return Positioned(
      top: 60,
      left: 20,
      right: 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [

          // ✅ ALWAYS visible: App Logo + Name
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              color: Colors.black38,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                 crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.location_on_rounded,size: 30,),
                        Image.asset(
                          "assets/images/loconame.png",
                          width: 80,
                          height: 32,
                          fit: BoxFit.contain,
                        ),
                        // const SizedBox(width: 8),
                        // const Text(
                        //   'LOCO',
                        //   style: TextStyle(
                        //     fontWeight: FontWeight.bold,
                        //     fontSize: 18,
                        //     color: Colors.white,
                        //   ),
                        // ),
                      ],
                    ),
                    SizedBox(height: 10,),
                    Row(
                      children: [
                        Image.asset('assets/images/transparent.png',height: 15,
                        width: 30,
                        color: Colors.white,),
                        const SizedBox(width: 2),
                        Text('Bhagat Technovations',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 10,
                          color: Colors.white,
                        ),)
                      ],
                    )
                  ],
                ),
              ),
            ),
          ),

          // ✅ ONLY visible on SECOND SCREEN (My Items / Scanner)
          if (_selectedIndex == 1)
            _glassButton(
              icon: _isScanning ? Icons.stop : Icons.bluetooth_searching,
              onTap: _isScanning
                  ? () {
                FlutterBluePlus.stopScan();
                setState(() => _isScanning = false);
              }
                  : () => _startTagScan(isAuto: false),
              color: _isScanning ? Colors.redAccent : colorScheme.primary,
              iconColor: Colors.white,
            ),
        ],
      ),
    );
  }

  // ---------------- DRAGGABLE SHEET ----------------
  Widget _buildDraggableSheet(ThemeData theme, ColorScheme colorScheme) {
    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: 0.45, // 👈 FIXED, NEVER change dynamically
      minChildSize: 0.2,
      maxChildSize: 0.95,
      snap: true,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: const [
              BoxShadow(color: Colors.black12, blurRadius: 10, spreadRadius: 2),
            ],
          ),
          child: Column(
            children: [
              // Drag Handle (IMPORTANT)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (_) {},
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

              Expanded(
                child: _selectedIndex == 0
                    ? _buildMyItemsList(scrollController)
                    : _buildMapSheetContent(scrollController, theme),
              ),
            ],
          ),
        );
      },
    );
  }


  // --- TAB 1: SCANNER ---
  Widget _buildMapSheetContent(ScrollController controller, ThemeData theme) {
    if (_connectedDevice != null) {
      return SingleChildScrollView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        child: _buildConnectedDeviceView(theme),
      );
    }

    if (_isScanning && _scanResults.isEmpty) {
      return _emptyScrollableState(
        controller: controller,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text("Auto-detecting..."),
          ],
        ),
      );
    }


    return ListView.builder(
      controller: controller,
      itemCount: _scanResults.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text("Nearby Devices", style: theme.textTheme.titleMedium),
          );
        }
        final result = _scanResults[index - 1];
        return ListTile(
          leading: const Icon(Icons.bluetooth),
          title: Text(result.device.platformName.isNotEmpty ? result.device.platformName : "Unknown Tag"),
          subtitle: Text("RSSI: ${result.rssi}"),
          trailing: ElevatedButton(
            onPressed: () => _connectToDevice(result.device),
            child: const Text("Find"),
          ),
        );
      },
    );
  }
  Widget _emptyScrollableState({
    required ScrollController controller,
    required Widget child,
  }) {
    return ListView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Center(child: child),
        const SizedBox(height: 400), // 👈 critical: allows drag
      ],
    );
  }


  // --- TAB 2: MY ITEMS (FIRESTORE) ---
  Widget _buildMyItemsList(ScrollController controller) {
    if (_devicesRef == null) {
      return _emptyScrollableState(controller: controller, child: Text(
        "Please log in to view your saved devices",
        style: Theme.of(context).textTheme.bodyMedium,
      ));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _devicesRef!.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text("Error loading devices"));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

        final data = snapshot.requireData;
        if (data.docs.isEmpty) {
          return _emptyScrollableState(
          controller: controller,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.inventory_2_outlined, size: 48),
              SizedBox(height: 12),
              Text(
                "No devices saved yet",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );
        }

        return ListView.builder(
          controller: controller,
          itemCount: data.size + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text("My Saved Devices", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              );
            }

            final doc = data.docs[index - 1];
            final deviceData = doc.data() as Map<String, dynamic>;
            final name = deviceData['name'] ?? 'Unknown';
            final lat = deviceData['lastLat'] as double?;
            final lng = deviceData['lastLng'] as double?;
            final theme = Theme.of(context);
            final colorScheme = theme.colorScheme;

            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colorScheme.surface,
                    colorScheme.surfaceVariant.withOpacity(
                      theme.brightness == Brightness.dark ? 0.6 : 0.9,
                    ),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.shadow.withOpacity(
                      theme.brightness == Brightness.dark ? 0.35 : 0.12,
                    ),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    if (lat != null && lng != null) {
                      setState(() => _selectedIndex = 0);
                      _controller.future.then((c) {
                        c.animateCamera(
                          CameraUpdate.newLatLngZoom(LatLng(lat, lng), 19),
                        );
                      });
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        // ------------------
                        // Leading Icon
                        // ------------------
                        Container(
                          height: 54,
                          width: 54,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: LinearGradient(
                              colors: [
                                colorScheme.primary.withOpacity(0.9),
                                colorScheme.primary.withOpacity(0.6),
                              ],
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Image.asset(
                              "assets/images/shoeimage.png",
                              fit: BoxFit.contain,
                             // color: Colors.white,
                            ),
                          ),
                        ),

                        const SizedBox(width: 14),

                        // ------------------
                        // Title & Subtitle
                        // ------------------
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),

                              const SizedBox(height: 6),

                              Row(
                                children: [
                                  Icon(
                                    lat != null
                                        ? Icons.location_on_rounded
                                        : Icons.location_off_rounded,
                                    size: 16,
                                    color: lat != null
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    lat != null
                                        ? "View on map"
                                        : "Location unavailable",
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w500,
                                      color: lat != null
                                          ? colorScheme.primary
                                          : colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // ------------------
                        // Menu
                        // ------------------
                        PopupMenuButton<String>(
                          color: colorScheme.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          icon: Icon(
                            Icons.more_vert_rounded,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text("Edit name"),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text("Remove"),
                            ),
                          ],
                          onSelected: (value) {
                            if (value == 'edit') {
                              _showEditNameDialog(doc.id, name);
                            } else if (value == 'delete') {
                              _devicesRef!.doc(doc.id).delete();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );

          },
        );
      },
    );
  }

  // ---------------- CONNECTED VIEW & RADAR ----------------
  Widget _buildConnectedDeviceView(ThemeData theme) {
    double signalStrength = ((_currentRssi + 100) / 60).clamp(0.0, 1.0);
    Color radarColor = Color.lerp(Colors.red, Colors.green, signalStrength)!;

    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Tracking", style: theme.textTheme.bodySmall),
                  Text(_connectedDevice!.platformName, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => _showEditNameDialog(_connectedDevice!.remoteId.str, _connectedDevice!.platformName),
              )
            ],
          ),
          const SizedBox(height: 30),
          Stack(
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                width: 200 * signalStrength + 100,
                height: 200 * signalStrength + 100,
                decoration: BoxDecoration(shape: BoxShape.circle, color: radarColor.withOpacity(0.2)),
              ),
              Container(
                width: 100, height: 100,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: radarColor.withOpacity(0.8),
                    boxShadow: [BoxShadow(color: radarColor, blurRadius: 20, spreadRadius: 5)]
                ),
                child: const Icon(Icons.bluetooth_connected, size: 40, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            signalStrength > 0.8 ? "It's here!" : signalStrength > 0.4 ? "Getting Warmer..." : "Searching...",
            style: theme.textTheme.titleLarge?.copyWith(color: radarColor, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 30),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _disconnectDevice,
              icon: const Icon(Icons.close),
              label: const Text("Disconnect"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.withOpacity(0.1),
                foregroundColor: Colors.red,
              ),
            ),
          )
        ],
      ),
    );
  }

  // ---------------- HELPERS ----------------
  void _showEditNameDialog(String docId, String currentName) {
    final txtController = TextEditingController(text: currentName);
    showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Edit Device Name"),
          content: TextField(
            controller: txtController,
            decoration: const InputDecoration(labelText: "New Name"),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
            TextButton(
                onPressed: () {
                  _updateDeviceName(docId, txtController.text);
                  Navigator.pop(context);
                },
                child: const Text("Save")
            ),
          ],
        )
    );
  }

  Widget _glassContainer({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: Colors.white.withOpacity(0.85),
          child: child,
        ),
      ),
    );
  }

  Widget _glassButton({required IconData icon, required VoidCallback onTap, required Color color, required Color iconColor}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 50, width: 50,
            decoration: BoxDecoration(color: color.withOpacity(0.85), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: iconColor),
          ),
        ),
      ),
    );
  }
}

// Map styles...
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