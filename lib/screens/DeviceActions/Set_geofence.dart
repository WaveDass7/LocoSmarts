import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../../utils/add_geofence.dart';

class GeofenceManagerScreen extends StatefulWidget {
  final String documentReferenceId;

  const GeofenceManagerScreen({
    super.key,
    required this.documentReferenceId,
  });

  @override
  State<GeofenceManagerScreen> createState() => _GeofenceManagerScreenState();
}

class _GeofenceManagerScreenState extends State<GeofenceManagerScreen> {
  // ── Palette ──────────────────────────────────────────────────────────────
  static const _bg         = Color(0xFF060D1A);
  static const _surface    = Color(0xFF0C1A2E);
  static const _card       = Color(0xFF0F1F36);
  static const _border     = Color(0xFF1A3456);
  static const _cyan       = Color(0xFF005BBB);
  static const _label      = Color(0xFFE2EEFF);
  static const _muted      = Color(0xFF5A84B8);
  static const _mutedDim   = Color(0xFF2A4870);
  static const _danger     = Color(0xFFFF3B30);

  final Map<String, Future<String>> _addressCache = {};
  Position? _currentPosition;

  @override
  void initState() {
    super.initState();
    _fetchCurrentLocation();
  }

  Future<void> _fetchCurrentLocation() async {
    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (mounted) setState(() => _currentPosition = pos);
    } catch (_) {}
  }

  Future<String> _getAddress(String key, double lat, double lng) {
    if (_addressCache.containsKey(key)) return _addressCache[key]!;
    final future = placemarkFromCoordinates(lat, lng).then((marks) {
      if (marks.isEmpty) return 'Unknown location';
      final p = marks.first;
      return [p.name, p.locality, p.administrativeArea]
          .where((e) => e != null && e!.isNotEmpty)
          .join(', ');
    }).catchError((_) => 'Location unavailable');
    _addressCache[key] = future;
    return future;
  }

  Future<void> _deleteGeofence(String key) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: _card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _border, width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _danger.withOpacity(0.12),
                    border: Border.all(color: _danger.withOpacity(0.30), width: 1),
                  ),
                  child: const Icon(Icons.delete_outline_rounded, size: 16, color: _danger),
                ),
                const SizedBox(width: 12),
                const Text('Delete Geofence',
                    style: TextStyle(color: _label, fontSize: 16, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 14),
              const Text(
                'This zone will be permanently removed and the device will no longer be monitored within it.',
                style: TextStyle(color: _muted, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context, false),
                    child: Container(
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _border, width: 1),
                      ),
                      child: const Text('Cancel',
                          style: TextStyle(color: _muted, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context, true),
                    child: Container(
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _danger.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _danger.withOpacity(0.40), width: 1),
                      ),
                      child: const Text('Delete',
                          style: TextStyle(color: _danger, fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance
          .collection('chip_details')
          .doc(widget.documentReferenceId)
          .update({'geofences.$key': FieldValue.delete()});
    }
  }

  void _openAddGeofence() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddGeofenceScreen(
          documentReferenceId: widget.documentReferenceId,
          // Pass current location so the map opens centred on the user
          initialLat: _currentPosition?.latitude,
          initialLng: _currentPosition?.longitude,
        ),
      ),
    );
  }

  // ── BUILD ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: _muted),
        ),
        title: const Text(
          'Geofences',
          style: TextStyle(color: _label, fontSize: 17, fontWeight: FontWeight.w700),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _border),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('chip_details')
            .doc(widget.documentReferenceId)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _cyan),
            );
          }

          final data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          final geofences = Map<String, dynamic>.from(data['geofences'] ?? {});

          return Stack(
            children: [
              geofences.isEmpty
                  ? _buildEmptyState()
                  : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                itemCount: geofences.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final key   = geofences.keys.elementAt(index);
                  final value = Map<String, dynamic>.from(geofences[key]);
                  return _buildGeofenceTile(key, value);
                },
              ),

              // ── FAB ────────────────────────────────────────────────────
              Positioned(
                right: 16, bottom: 24,
                child: GestureDetector(
                  onTap: _openAddGeofence,
                  child: Container(
                    height: 52, width: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _cyan,
                      boxShadow: [
                        BoxShadow(
                          color: _cyan.withOpacity(0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 24),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── EMPTY STATE ───────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _cyan.withOpacity(0.10),
                border: Border.all(color: _cyan.withOpacity(0.25), width: 1),
              ),
              child: const Icon(Icons.gps_off_rounded, size: 30, color: _muted),
            ),
            const SizedBox(height: 20),
            const Text(
              'No Geofences Yet',
              style: TextStyle(
                  color: _label, fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Tap + to draw a safe zone.\nYou\'ll get an alert whenever the device leaves it.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontSize: 13, height: 1.55),
            ),
          ],
        ),
      ),
    );
  }

  // ── GEOFENCE TILE ─────────────────────────────────────────────────────────

  Widget _buildGeofenceTile(String key, Map<String, dynamic> value) {
    final radius    = (value['radiusKm'] as num).toDouble();
    final lat       = (value['latitude']  as num).toDouble();
    final lng       = (value['longitude'] as num).toDouble();
    final createdAt = value['createdAt'];

    String formattedDate = '';
    if (createdAt is Timestamp) {
      final d = createdAt.toDate();
      formattedDate = '${d.day}/${d.month}/${d.year}';
    }

    // Radius size bucket → colour
    Color zoneColor;
    if (radius <= 0.3)      zoneColor = const Color(0xFF34C759);
    else if (radius <= 1.0) zoneColor = const Color(0xFF0A84FF);
    else                    zoneColor = const Color(0xFFFF9F0A);

    return Container(
      decoration: BoxDecoration(
        color:        _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ── Zone icon ──────────────────────────────────────────────
            Container(
              width: 46, height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: zoneColor.withOpacity(0.12),
                border: Border.all(color: zoneColor.withOpacity(0.30), width: 1),
              ),
              child: Center(
                child: Text(
                  '${radius.toStringAsFixed(radius < 1 ? 2 : 1)}km',
                  style: TextStyle(
                      color: zoneColor, fontSize: 10,
                      fontWeight: FontWeight.w800, letterSpacing: 0.2),
                ),
              ),
            ),
            const SizedBox(width: 13),

            // ── Info ───────────────────────────────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Address (async)
                  FutureBuilder<String>(
                    future: _getAddress(key, lat, lng),
                    builder: (context, snap) {
                      final text = snap.data ?? 'Resolving location…';
                      return Text(text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: _label, fontSize: 13, fontWeight: FontWeight.w600));
                    },
                  ),
                  const SizedBox(height: 4),

                  // Coordinates
                  Text(
                    '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),

                  if (formattedDate.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(children: [
                      const Icon(Icons.calendar_today_rounded,
                          size: 9, color: _mutedDim),
                      const SizedBox(width: 4),
                      Text('Added $formattedDate',
                          style: const TextStyle(color: _mutedDim, fontSize: 10)),
                    ]),
                  ],
                ],
              ),
            ),

            // ── Delete ─────────────────────────────────────────────────
            GestureDetector(
              onTap: () => _deleteGeofence(key),
              child: Container(
                width: 32, height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _danger.withOpacity(0.08),
                  border: Border.all(color: _danger.withOpacity(0.20), width: 1),
                ),
                child: const Icon(Icons.delete_outline_rounded,
                    size: 14, color: _danger),
              ),
            ),
          ],
        ),
      ),
    );
  }
}