import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shimmer/shimmer.dart';
import 'package:share_plus/share_plus.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart'; // add url_launcher to pubspec.yaml

// --- INTERNAL IMPORTS ---
import '../../businesslogic/parent_provider.dart';
import '../../utils/action_dock.dart';
import '../../utils/action_tile.dart';
import '../DeviceActions/DashBoard.dart';
import '../DeviceActions/Edit_child.dart';
import '../DeviceActions/Set_geofence.dart';

// ─── Top-level haversine (used by status bar widget) ─────────────────────────
double _haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const R = 6371.0;
  final dLat = (lat2 - lat1) * (math.pi / 180);
  final dLng = (lng2 - lng1) * (math.pi / 180);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * (math.pi / 180)) *
          math.cos(lat2 * (math.pi / 180)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

// ─── Status message model ─────────────────────────────────────────────────────
class _StatusMessage {
  final IconData icon;
  final String   text;
  final Color    accentColor;
  const _StatusMessage({
    required this.icon,
    required this.text,
    required this.accentColor,
  });
}

// ═════════════════════════════════════════════════════════════════════════════
//  LIVE STATUS BAR  — cycling animated pill, below branding row
// ═════════════════════════════════════════════════════════════════════════════

class _LiveStatusBar extends StatefulWidget {
  final Map<String, dynamic>? chipData;
  final String childName;

  const _LiveStatusBar({required this.chipData, required this.childName});

  @override
  State<_LiveStatusBar> createState() => _LiveStatusBarState();
}

class _LiveStatusBarState extends State<_LiveStatusBar>
    with TickerProviderStateMixin {
  // animation
  late final AnimationController _pulseCtrl;
  late final Animation<double>   _pulse;
  // Continuously rotating gradient border
  late final AnimationController _borderCtrl;

  // cycling
  Timer? _cycleTimer;
  int    _messageIndex = 0;

  // expand / collapse
  bool _isExpanded = false;

  // computed
  List<_StatusMessage> _messages      = [];
  bool                 _isOutOfZone   = false;
  bool                 _hasGeofences  = false;

  // ── lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulse = CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut);
    // Border sweep: one full rotation every 2.4 s, never stops
    _borderCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _rebuildMessages();
    _startCycle();
  }

  @override
  void didUpdateWidget(_LiveStatusBar old) {
    super.didUpdateWidget(old);
    if (old.chipData != widget.chipData || old.childName != widget.childName) {
      _rebuildMessages();
    }
  }

  @override
  void dispose() {
    _cycleTimer?.cancel();
    _pulseCtrl.dispose();
    _borderCtrl.dispose();
    super.dispose();
  }

  // ── message builder ────────────────────────────────────────────────────────

  void _rebuildMessages() {
    final data = widget.chipData;
    if (data == null) {
      if (mounted) setState(() => _messages = []);
      return;
    }

    final lat        = (data['lat']           as num?)?.toDouble();
    final lng        = (data['lng']           as num?)?.toDouble();
    final speed      = (data['speed']         as num?)?.toInt() ?? 0;
    final battery    = (data['battery_level'] as num?)?.toInt() ?? 0;
    final isCharging = data['charging'] == true;
    final geofences  = data['geofences'] as Map<String, dynamic>?;
    final name       = widget.childName.isNotEmpty
        ? widget.childName.toUpperCase()
        : 'CHILD';

    // ── geofence check ─────────────────────────────────────────────────────
    _hasGeofences = geofences != null && geofences.isNotEmpty;
    _isOutOfZone  = false;
    int zoneCount = 0;

    if (_hasGeofences && lat != null && lng != null) {
      _isOutOfZone = true; // assume out until proven inside at least one
      zoneCount    = geofences!.length;
      for (final gf in geofences.values) {
        if (gf is! Map<String, dynamic>) continue;
        final gfLat    = (gf['latitude']  as num?)?.toDouble();
        final gfLng    = (gf['longitude'] as num?)?.toDouble();
        final gfRadius = (gf['radiusKm']  as num?)?.toDouble();
        if (gfLat == null || gfLng == null || gfRadius == null) continue;
        if (_haversineKm(lat, lng, gfLat, gfLng) <= gfRadius) {
          _isOutOfZone = false;
          break;
        }
      }
    }

    // ── build message list ─────────────────────────────────────────────────
    final msgs = <_StatusMessage>[];

    // 1 · Geofence status (always first if geofences exist)
    if (_hasGeofences) {
      msgs.add(_isOutOfZone
          ? _StatusMessage(
        icon:        Icons.warning_amber_rounded,
        text:        '$name LEFT THE SAFE ZONE',
        accentColor: const Color(0xFFFF3B30),
      )
          : _StatusMessage(
        icon:        Icons.verified_user_rounded,
        text:        '$name IS SAFE  ·  $zoneCount ZONE${zoneCount != 1 ? "S" : ""}',
        accentColor: const Color(0xFF30D158),
      ));
    }

    // 2 · Movement
    if (speed > 2) {
      msgs.add(_StatusMessage(
        icon:        Icons.directions_run_rounded,
        text:        'ON THE MOVE  ·  $speed KM/H',
        accentColor: const Color(0xFF0A84FF),
      ));
    } else {
      msgs.add(_StatusMessage(
        icon:        Icons.my_location_rounded,
        text:        'STATIONARY',
        accentColor: const Color(0xFF636366),
      ));
    }

    // 3 · Battery / charging
    if (isCharging) {
      msgs.add(_StatusMessage(
        icon:        Icons.battery_charging_full_rounded,
        text:        'CHARGING  ·  $battery%',
        accentColor: const Color(0xFFFFD60A),
      ));
    } else if (battery <= 20) {
      msgs.add(_StatusMessage(
        icon:        Icons.battery_alert_rounded,
        text:        'LOW BATTERY  ·  $battery%',
        accentColor: const Color(0xFFFF9F0A),
      ));
    } else {
      msgs.add(_StatusMessage(
        icon:        Icons.battery_std_rounded,
        text:        'BATTERY  ·  $battery%',
        accentColor: const Color(0xFF30D158),
      ));
    }

    // 4 · Speed detail (additional when moving)
    if (speed > 0) {
      msgs.add(_StatusMessage(
        icon:        Icons.speed_rounded,
        text:        'SPEED  ·  $speed KM/H',
        accentColor: const Color(0xFF5E5CE6),
      ));
    }

    if (mounted) {
      setState(() {
        _messages     = msgs;
        if (_messageIndex >= msgs.length) _messageIndex = 0;
      });
    }
  }

  void _startCycle() {
    _cycleTimer?.cancel();
    _cycleTimer = Timer.periodic(const Duration(milliseconds: 3200), (_) {
      if (!mounted || _messages.length <= 1) return;
      setState(() => _messageIndex = (_messageIndex + 1) % _messages.length);
    });
  }

  // ── build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_messages.isEmpty) return const SizedBox.shrink();

    final msg    = _messages[_messageIndex];
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // ── Palette switches with system theme ────────────────────────────────
    final bgInner    = isDark ? const Color(0xFF080F1E) : Colors.white;
    final labelColor = isDark ? const Color(0xFFE2EEFF) : const Color(0xFF0B1628);
    final mutedColor = isDark ? const Color(0xFF5A84B8) : const Color(0xFF5070A0);

    // Gradient palette — deep midnight navy
    const electricBlue = Color(0xFF003A8C);
    const cyan         = Color(0xFF005BBB);
    const indigo       = Color(0xFF0D1F5C);
    const deepBlue     = Color(0xFF040D2E);

    // Expanded panel data
    final data       = widget.chipData;
    final battery    = (data?['battery_level'] as num?)?.toInt() ?? 0;
    final isCharging = data?['charging'] == true;
    final speed      = (data?['speed']    as num?)?.toInt() ?? 0;
    final lat        = (data?['lat']      as num?)?.toDouble();
    final lng        = (data?['lng']      as num?)?.toDouble();
    final geofences  = data?['geofences'] as Map<String, dynamic>?;
    final zoneCount  = geofences?.length ?? 0;

    Color batteryColor = const Color(0xFF34C759);
    if (battery <= 20)      batteryColor = const Color(0xFFFF3B30);
    else if (battery <= 50) batteryColor = const Color(0xFFFF9F0A);

    return AnimatedBuilder(
      animation: Listenable.merge([_pulse, _borderCtrl]),
      builder: (_, __) {
        final p     = _pulse.value;
        final angle = _borderCtrl.value * 2 * math.pi;
        final bx    = math.cos(angle);
        final by    = math.sin(angle);

        return GestureDetector(
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin:  Alignment(bx,  by),
                end:    Alignment(-bx, -by),
                colors: const [electricBlue, cyan, indigo, deepBlue, electricBlue],
                stops:  const [0.0, 0.25, 0.52, 0.78, 1.0],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color:        electricBlue.withOpacity(
                      (isDark ? 0.40 : 0.25) + 0.12 * p),
                  blurRadius:   18 + 8 * p,
                  spreadRadius: _isOutOfZone ? 2.5 : 0.5,
                ),
              ],
            ),
            padding: const EdgeInsets.all(2.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14.5),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color:        bgInner,
                  borderRadius: const BorderRadius.all(Radius.circular(14.5)),
                ),
                child: Column(
                  mainAxisSize:       MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // ── ROW 1: BRANDING + chevron ──────────────────────────
                    Row(
                      children: [
                        ShaderMask(
                          blendMode: BlendMode.srcIn,
                          shaderCallback: (bounds) => LinearGradient(
                            begin: Alignment(bx, by),
                            end:   Alignment(-bx, -by),
                            colors: const [Color(0xFFB8D4FF), Colors.white, Color(0xFFB8D4FF)],
                          ).createShader(bounds),
                          child: Image.asset(
                            'assets/images/loconame.png',
                            height: 22,
                            fit:    BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 5),
                        ShaderMask(
                          blendMode: BlendMode.srcIn,
                          shaderCallback: (bounds) => LinearGradient(
                            begin: Alignment(bx, by),
                            end:   Alignment(-bx, -by),
                            colors: const [Color(0xFF7AADFF), Color(0xFFB8D4FF), Color(0xFF7AADFF)],
                          ).createShader(bounds),
                          child: const Text(
                            'smarts',
                            style: TextStyle(
                              fontSize:      13,
                              fontWeight:    FontWeight.w800,
                              letterSpacing: 1.2,
                              height:        1.0,
                            ),
                          ),
                        ),
                        const Spacer(),
                        AnimatedRotation(
                          turns:    _isExpanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 250),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size:  16,
                            color: mutedColor,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 5),

                    // ── Separator ──────────────────────────────────────────
                    Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [
                          cyan.withOpacity(0.0),
                          cyan.withOpacity(0.50 + 0.25 * p),
                          cyan.withOpacity(0.0),
                        ]),
                      ),
                    ),

                    const SizedBox(height: 5),

                    // ── ROW 2: LIVE STATUS TICKER ──────────────────────────
                    Row(
                      children: [
                        // Pulsing live dot
                        Container(
                          width: 6, height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: msg.accentColor,
                            boxShadow: [
                              BoxShadow(
                                color:        msg.accentColor.withOpacity(0.7 * p),
                                blurRadius:   6,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Icon(msg.icon,
                              key: ValueKey(msg.icon),
                              color: msg.accentColor, size: 13),
                        ),
                        const SizedBox(width: 5),
                        // Status text — solid background ensures visibility
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 320),
                            transitionBuilder: (child, anim) => SlideTransition(
                              position: Tween<Offset>(
                                  begin: const Offset(0.10, 0),
                                  end:   Offset.zero)
                                  .animate(CurvedAnimation(
                                  parent: anim,
                                  curve:  Curves.easeOutCubic)),
                              child: FadeTransition(opacity: anim, child: child),
                            ),
                            child: Text(
                              msg.text,
                              key:      ValueKey(_messageIndex),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color:         labelColor,
                                fontSize:      10,
                                fontWeight:    FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Progress pips
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(_messages.length, (i) {
                            final active = i == _messageIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 280),
                              margin:   const EdgeInsets.only(left: 3),
                              width:    active ? 14 : 4,
                              height:   4,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(2),
                                color: active
                                    ? msg.accentColor
                                    : mutedColor.withOpacity(0.35),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),

                    // ── EXPANDED DROPDOWN ──────────────────────────────────
                    AnimatedSize(
                      duration: const Duration(milliseconds: 280),
                      curve:    Curves.easeInOutCubic,
                      child: _isExpanded
                          ? Column(
                        mainAxisSize:       MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 10),
                          Container(
                            height: 1,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [
                                cyan.withOpacity(0.0),
                                cyan.withOpacity(0.40),
                                cyan.withOpacity(0.0),
                              ]),
                            ),
                          ),
                          const SizedBox(height: 10),

                          // All status messages
                          ...List.generate(_messages.length, (i) {
                            final m      = _messages[i];
                            final active = i == _messageIndex;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Row(children: [
                                Container(
                                  width: 4, height: 4,
                                  margin: const EdgeInsets.only(right: 7),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: active
                                        ? m.accentColor
                                        : mutedColor.withOpacity(0.35),
                                  ),
                                ),
                                Icon(m.icon,
                                    size:  11,
                                    color: active ? m.accentColor : mutedColor),
                                const SizedBox(width: 5),
                                Text(
                                  m.text,
                                  style: TextStyle(
                                    fontSize:      9.5,
                                    fontWeight:    active ? FontWeight.w700 : FontWeight.w500,
                                    color:         active ? labelColor : mutedColor,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ]),
                            );
                          }),

                          // Battery bar
                          const SizedBox(height: 2),
                          Row(children: [
                            Icon(
                              isCharging
                                  ? Icons.battery_charging_full_rounded
                                  : Icons.battery_std_rounded,
                              size: 11, color: batteryColor,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isCharging
                                  ? 'Charging · $battery%'
                                  : 'Battery · $battery%',
                              style: TextStyle(
                                fontSize:   9.5,
                                fontWeight: FontWeight.w600,
                                color:      batteryColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value:           battery / 100,
                                  minHeight:       4,
                                  backgroundColor: mutedColor.withOpacity(0.20),
                                  valueColor:      AlwaysStoppedAnimation(batteryColor),
                                ),
                              ),
                            ),
                          ]),

                          // Info chips row
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            children: [
                              _infoChip(
                                icon:       Icons.speed_rounded,
                                label:      '$speed km/h',
                                color:      const Color(0xFF5E5CE6),
                                labelColor: labelColor,
                                mutedColor: mutedColor,
                              ),
                              if (_hasGeofences)
                                _infoChip(
                                  icon:       _isOutOfZone
                                      ? Icons.warning_amber_rounded
                                      : Icons.verified_user_rounded,
                                  label:      _isOutOfZone
                                      ? 'OUT OF ZONE'
                                      : '$zoneCount ZONE${zoneCount != 1 ? "S" : ""}',
                                  color:      _isOutOfZone
                                      ? const Color(0xFFFF3B30)
                                      : const Color(0xFF34C759),
                                  labelColor: labelColor,
                                  mutedColor: mutedColor,
                                ),
                              if (lat != null && lng != null)
                                _infoChip(
                                  icon:       Icons.location_on_rounded,
                                  label:      '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}',
                                  color:      const Color(0xFF0A84FF),
                                  labelColor: labelColor,
                                  mutedColor: mutedColor,
                                ),
                            ],
                          ),

                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              'TAP TO COLLAPSE',
                              style: TextStyle(
                                fontSize:      7.5,
                                fontWeight:    FontWeight.w600,
                                color:         mutedColor.withOpacity(0.55),
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                        ],
                      )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _infoChip({
    required IconData icon,
    required String   label,
    required Color    color,
    required Color    labelColor,
    required Color    mutedColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color:        color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(6),
        border:       Border.all(color: color.withOpacity(0.35), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize:      9,
              fontWeight:    FontWeight.w700,
              color:         color,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  DEVICES SCREEN
// ═════════════════════════════════════════════════════════════════════════════

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  // ---------------- CONTROLLERS ----------------
  final Completer<GoogleMapController> _mapController = Completer();
  final DraggableScrollableController  _sheetController =
  DraggableScrollableController();

  // ---------------- STATE ----------------
  StreamSubscription<QuerySnapshot>? _chipSubscription;
  Set<Marker>   _markers   = {};
  Set<Circle>   _circles   = {};
  Set<Polyline> _polylines = {};
  List<DocumentSnapshot> _childDocs  = [];
  bool _isLoading          = true;
  bool _isMapReady         = false;
  bool _hasInitialZoomHappened = false;

  String? _selectedChildId;
  String? _selectedChipId;

  // ---------------- CACHES ----------------
  final Map<String, BitmapDescriptor>    _markerIconCache    = {};
  /// Tracks which photo URL was used to generate each cached marker icon.
  /// Only regenerate when this changes — avoids redundant network + canvas work.
  final Map<String, String?>             _markerPhotoUrlCache = {};
  final Map<String, Map<String, dynamic>> _childDataCache     = {};
  final Map<String, String>              _addressCache        = {};

  // --- Path Tracing ---
  final Map<String, List<LatLng>> _pathHistory        = {};
  final Map<String, LatLng>       _lastKnownPositions = {};
  static const int _maxTrailPoints = 200;

  // --- Smooth Marker Animation ---
  final Map<String, LatLng>  _animatedPositions      = {};
  final Map<String, Timer>   _markerAnimationTimers  = {};

  // --- Chip Row Scroll ---
  final ScrollController _chipRowScrollController = ScrollController();

  // ──────────────────────────────────────────────────────────────────────────
  //  INIT / DISPOSE
  // ──────────────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _initUserAndData();
  }

  @override
  void dispose() {
    _chipSubscription?.cancel();
    _sheetController.dispose();
    _chipRowScrollController.dispose();
    for (final t in _markerAnimationTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  INIT & DATA
  // ──────────────────────────────────────────────────────────────────────────

  void _initUserAndData() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    _chipSubscription = FirebaseFirestore.instance
        .collection('chip_details')
        .where('parent_id', arrayContains: user.uid)
        .snapshots()
        .listen(_handleNewChipData, onError: (e) {
      debugPrint("Chip stream error: $e");
      if (mounted) setState(() => _isLoading = false);
    });
  }

  Future<void> _handleNewChipData(QuerySnapshot snapshot) async {
    if (!mounted) return;

    if (_selectedChildId == null && snapshot.docs.isNotEmpty) {
      final first = snapshot.docs.first.data() as Map<String, dynamic>;
      _selectedChildId = first['child_id'];
      _selectedChipId  = first['doc_id'];
    }

    setState(() {
      _childDocs = snapshot.docs;
      _isLoading = false;
    });

    final Set<Marker> newMarkers = {};
    final Set<Circle> newCircles = {};

    for (var chipDoc in snapshot.docs) {
      final data = chipDoc.data() as Map<String, dynamic>;

      final String? childId = data['child_id'];
      final double? lat     = (data['lat'] as num?)?.toDouble();
      final double? lng     = (data['lng'] as num?)?.toDouble();

      if (childId == null || lat == null || lng == null) continue;

      // --- Fetch child details & address ---
      if (!_childDataCache.containsKey(childId)) {
        _fetchAndCacheChildData(childId);
      }
      if (!_addressCache.containsKey(childId)) {
        _fetchAddress(childId, lat, lng);
      }

      // --- Marker generation — only when photo URL actually changes -------
      final currentPhotoUrl = _childDataCache[childId]?['photo_url'] as String?;
      final needsRegeneration = !_markerIconCache.containsKey(childId) ||
          (_childDataCache.containsKey(childId) &&
              _markerPhotoUrlCache[childId] != currentPhotoUrl);

      if (needsRegeneration) {
        await _generateCustomMarker(childId, currentPhotoUrl);
        _markerPhotoUrlCache[childId] = currentPhotoUrl;
      }

      // --- Path tracing ---
      final newPos  = LatLng(lat, lng);
      final lastPos = _lastKnownPositions[childId];
      if (lastPos == null ||
          lastPos.latitude  != newPos.latitude ||
          lastPos.longitude != newPos.longitude) {
        _pathHistory[childId] ??= [];
        _pathHistory[childId]!.add(newPos);
        if (_pathHistory[childId]!.length > _maxTrailPoints) {
          _pathHistory[childId]!.removeAt(0);
        }
        final LatLng animFrom =
            _animatedPositions[childId] ?? lastPos ?? newPos;
        _animateMarkerTo(childId, animFrom, newPos);
        _lastKnownPositions[childId] = newPos;

        if (childId == _selectedChildId && _isMapReady) {
          _focusOnChild(lat, lng);
        }
      }

      final childName = _childDataCache[childId]?['name'] ?? 'Loading...';
      final battery   = data['battery_level'] ?? '--';
      final markerPos = _animatedPositions[childId] ?? LatLng(lat, lng);

      // --- Build marker ---
      newMarkers.add(Marker(
        markerId: MarkerId(childId),
        position: markerPos,
        icon:     _markerIconCache[childId] ?? BitmapDescriptor.defaultMarker,
        zIndex:   _selectedChildId == childId ? 2 : 1,
        onTap: () {
          setState(() {
            _selectedChildId = childId;
            _selectedChipId  = data['doc_id'];
          });
          _scrollToSelectedChip(childId);
          // Show a brief directions prompt overlay
          _showDirectionsPromptForChild(childId, lat, lng, childName);
        },
        infoWindow: InfoWindow(
          title:   childName,
          snippet: '$battery% Battery',
        ),
      ));

      // --- Geofence circles ---
      if (data.containsKey('geofences') && data['geofences'] is Map) {
        final Map<String, dynamic> geofencesMap = data['geofences'];
        geofencesMap.forEach((gfId, gfData) {
          if (gfData is Map<String, dynamic>) {
            final double? gfLat      = (gfData['latitude']  as num?)?.toDouble();
            final double? gfLng      = (gfData['longitude'] as num?)?.toDouble();
            final double? gfRadiusKm = (gfData['radiusKm']  as num?)?.toDouble();
            if (gfLat != null && gfLng != null && gfRadiusKm != null) {
              newCircles.add(Circle(
                circleId:    CircleId('${childId}_$gfId'),
                center:      LatLng(gfLat, gfLng),
                radius:      gfRadiusKm * 1000,
                fillColor:   const Color(0xFF00C853).withOpacity(0.15),
                strokeColor: const Color(0xFF00C853),
                strokeWidth: 2,
              ));
            }
          }
        });
      }
    }

    // --- Polylines ---
    final Set<Polyline> newPolylines = {};
    _pathHistory.forEach((childId, points) {
      if (points.length > 1) {
        final bool isSelected = childId == _selectedChildId;
        newPolylines.add(Polyline(
          polylineId: PolylineId(childId),
          points:     List.unmodifiable(points),
          color:      isSelected
              ? const Color(0xFF2979FF)
              : Colors.grey.withOpacity(0.5),
          width:     isSelected ? 5 : 3,
          startCap:  Cap.roundCap,
          endCap:    Cap.roundCap,
          jointType: JointType.round,
        ));
      }
    });

    setState(() {
      _markers   = newMarkers;
      _circles   = newCircles;
      _polylines = newPolylines;
    });

    if (!_hasInitialZoomHappened && newMarkers.isNotEmpty && _isMapReady) {
      _zoomToFit(newMarkers);
    }
  }

  Future<void> _fetchAndCacheChildData(String childId) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('child_details')
          .doc(childId)
          .get();

      if (doc.exists && doc.data() != null) {
        if (mounted) {
          setState(() => _childDataCache[childId] =
          doc.data() as Map<String, dynamic>);

          // Only regenerate marker if the photo URL is new/different
          final photoUrl = _childDataCache[childId]?['photo_url'] as String?;
          if (_markerPhotoUrlCache[childId] != photoUrl) {
            await _generateCustomMarker(childId, photoUrl);
            _markerPhotoUrlCache[childId] = photoUrl;
          }
        }
      }
    } catch (e) {
      debugPrint('Fetch child error: $e');
    }
  }

  Future<void> _fetchAddress(String childId, double lat, double lng) async {
    // Show coordinates immediately so the card never says "Locating..."
    if (mounted && !_addressCache.containsKey(childId)) {
      setState(() => _addressCache[childId] =
      '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}');
    }
    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        final place = placemarks[0];
        String address = [
          place.name,
          place.subLocality,
          place.locality,
        ].where((s) => s != null && s.isNotEmpty).join(', ');
        if (address.isEmpty) {
          address = '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
        }
        if (mounted) setState(() => _addressCache[childId] = address);
      }
    } catch (e) {
      debugPrint('Geocoding error: $e');
      // Coordinates already shown — no further update needed
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  HELPERS — selected chip data
  // ──────────────────────────────────────────────────────────────────────────

  Map<String, dynamic>? _getSelectedChipData() {
    if (_selectedChildId == null || _childDocs.isEmpty) return null;
    try {
      final doc = _childDocs.firstWhere(
            (d) =>
        (d.data() as Map<String, dynamic>)['child_id'] == _selectedChildId,
      );
      return doc.data() as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  DIRECTIONS
  // ──────────────────────────────────────────────────────────────────────────

  Future<void> _openDirections(double? lat, double? lng) async {
    if (lat == null || lng == null) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps.')),
        );
      }
    }
  }

  /// Themed floating snackbar shown when a marker is tapped.
  /// Light mode: white card with blue accent.
  /// Dark mode:  near-black card with blue accent.
  void _showDirectionsPromptForChild(
      String childId, double lat, double lng, String name) {
    final isDark  = Theme.of(context).brightness == Brightness.dark;
    final address = _addressCache[childId] ?? '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';

    final bgColor      = isDark ? const Color(0xFF13131A) : Colors.white;
    final borderColor  = const Color(0xFF0A84FF).withOpacity(0.45);
    final nameColor    = isDark ? Colors.white : Colors.black87;
    final addressColor = isDark
        ? Colors.white.withOpacity(0.40)
        : Colors.black.withOpacity(0.40);

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation:       0,
        behavior:        SnackBarBehavior.floating,
        duration:        const Duration(seconds: 5),
        margin: EdgeInsets.only(
          left:   12,
          right:  12,
          bottom: MediaQuery.of(context).padding.bottom + 362,
        ),
        padding: EdgeInsets.zero,
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color:        bgColor,
            borderRadius: BorderRadius.circular(14),
            border:       Border.all(color: borderColor, width: 1.2),
            boxShadow: [
              BoxShadow(
                color:       const Color(0xFF0A84FF).withOpacity(
                    isDark ? 0.18 : 0.10),
                blurRadius:  20,
                spreadRadius: 0,
                offset:      const Offset(0, 3),
              ),
              BoxShadow(
                color:       Colors.black.withOpacity(isDark ? 0.4 : 0.10),
                blurRadius:  12,
                offset:      const Offset(0, 2),
              ),
            ],
          ),
          child: Row(children: [
            // Pin icon circle
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0A84FF).withOpacity(0.12),
                border: Border.all(
                    color: const Color(0xFF0A84FF).withOpacity(0.30),
                    width: 1),
              ),
              child: const Icon(Icons.location_on_rounded,
                  color: Color(0xFF0A84FF), size: 17),
            ),
            const SizedBox(width: 11),

            // Name + address
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name,
                      style: TextStyle(
                          color:      nameColor,
                          fontSize:   13,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color:    addressColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            const SizedBox(width: 10),

            // Directions pill button
            GestureDetector(
              onTap: () {
                ScaffoldMessenger.of(context).clearSnackBars();
                _openDirections(lat, lng);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1A8FFF), Color(0xFF0055CC)],
                  ),
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: [
                    BoxShadow(
                      color:      const Color(0xFF0A84FF).withOpacity(0.30),
                      blurRadius: 8,
                      offset:     const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.directions_rounded,
                        color: Colors.white, size: 13),
                    SizedBox(width: 4),
                    Text('GO',
                        style: TextStyle(
                            color:         Colors.white,
                            fontSize:      11,
                            fontWeight:    FontWeight.w800,
                            letterSpacing: 0.5)),
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  SHARE
  // ──────────────────────────────────────────────────────────────────────────

  Future<void> _shareChildLocation(String childId) async {
    try {
      final chipDoc = _childDocs.firstWhere(
            (doc) =>
        (doc.data() as Map<String, dynamic>)['child_id'] == childId,
        orElse: () => throw Exception('Child not found'),
      );
      final data      = chipDoc.data() as Map<String, dynamic>;
      final double? lat = (data['lat'] as num?)?.toDouble();
      final double? lng = (data['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location data not available.')),
        );
        return;
      }
      final url       = 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
      final childName = _childDataCache[childId]?['name'] ?? 'My Child';
      await Share.share(
        "See $childName's current location: $url",
        subject: "$childName's Location",
      );
    } catch (e) {
      debugPrint('Error sharing location: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not share location.')),
      );
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  MAP CONTROL
  // ──────────────────────────────────────────────────────────────────────────

  void _focusOnChild(double? lat, double? lng) async {
    if (!_isMapReady || lat == null || lng == null) return;
    final controller = await _mapController.future;
    controller.animateCamera(CameraUpdate.newLatLngZoom(LatLng(lat, lng), 17));
  }

  Future<void> _zoomToFit(Set<Marker> markers) async {
    _hasInitialZoomHappened = true;
    final controller = await _mapController.future;
    if (markers.isEmpty) return;

    double minLat = markers.first.position.latitude;
    double maxLat = markers.first.position.latitude;
    double minLng = markers.first.position.longitude;
    double maxLng = markers.first.position.longitude;

    for (final m in markers) {
      minLat = m.position.latitude  < minLat ? m.position.latitude  : minLat;
      maxLat = m.position.latitude  > maxLat ? m.position.latitude  : maxLat;
      minLng = m.position.longitude < minLng ? m.position.longitude : minLng;
      maxLng = m.position.longitude > maxLng ? m.position.longitude : maxLng;
    }

    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        100,
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  MARKER ANIMATION
  // ──────────────────────────────────────────────────────────────────────────

  void _animateMarkerTo(String childId, LatLng from, LatLng to) {
    _markerAnimationTimers[childId]?.cancel();

    const int      totalSteps = 48;
    const Duration tick       = Duration(milliseconds: 25);
    int step = 0;

    _markerAnimationTimers[childId] = Timer.periodic(tick, (timer) {
      if (!mounted) { timer.cancel(); return; }
      step++;
      final double t    = (step / totalSteps).clamp(0.0, 1.0);
      final double ease = 1 - (1 - t) * (1 - t) * (1 - t);

      _animatedPositions[childId] = LatLng(
        from.latitude  + (to.latitude  - from.latitude)  * ease,
        from.longitude + (to.longitude - from.longitude) * ease,
      );

      final updated = _markers.map((m) {
        if (m.markerId.value == childId) {
          return m.copyWith(positionParam: _animatedPositions[childId]);
        }
        return m;
      }).toSet();

      setState(() => _markers = updated);

      if (t >= 1.0) {
        timer.cancel();
        _animatedPositions[childId] = to;
      }
    });
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  CHIP ROW SCROLL
  // ──────────────────────────────────────────────────────────────────────────

  void _scrollToSelectedChip(String childId) {
    final index = _childDocs.indexWhere(
          (doc) => (doc.data() as Map<String, dynamic>)['child_id'] == childId,
    );
    if (index < 0) return;
    const double cardWidth   = 232.0;
    const double listPadding = 20.0;
    final double targetOffset = listPadding + index * cardWidth;
    if (_chipRowScrollController.hasClients) {
      _chipRowScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  MARKER GENERATION
  // ──────────────────────────────────────────────────────────────────────────

  Future<void> _generateCustomMarker(String childId, String? photoUrl) async {
    try {
      ui.Image? image;

      if (photoUrl != null && photoUrl.isNotEmpty) {
        final ByteData data =
        await NetworkAssetBundle(Uri.parse(photoUrl)).load('');
        final Uint8List bytes = data.buffer.asUint8List();
        final ui.Codec codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth:  120,
          targetHeight: 120,
        );
        final ui.FrameInfo fi = await codec.getNextFrame();
        image = fi.image;
      }

      const int size   = 150;
      final recorder   = ui.PictureRecorder();
      final canvas     = Canvas(recorder);
      final paint      = Paint()..isAntiAlias = true;
      final double radius = size / 2;

      // Shadow
      paint.color = Colors.black.withOpacity(0.3);
      canvas.drawCircle(Offset(radius, radius + 5), radius, paint);

      // Border
      paint.color = Colors.white;
      canvas.drawCircle(Offset(radius, radius), radius, paint);

      // Inner fill
      paint.color = Colors.blue.shade600;
      canvas.drawCircle(Offset(radius, radius), radius - 6, paint);

      if (image != null) {
        final clipPath = Path()
          ..addOval(Rect.fromCircle(
              center: Offset(radius, radius), radius: radius - 10));
        canvas.clipPath(clipPath);
        final double imageOffset = (size - 120) / 2;
        canvas.drawImage(image, Offset(imageOffset, imageOffset), paint);
      } else {
        final iconData = Icons.person;
        final textPainter = TextPainter(textDirection: TextDirection.ltr);
        textPainter.text = TextSpan(
          text: String.fromCharCode(iconData.codePoint),
          style: TextStyle(
            fontSize:   80,
            fontFamily: iconData.fontFamily,
            color:      Colors.white,
          ),
        );
        textPainter.layout();
        textPainter.paint(
          canvas,
          Offset(radius - textPainter.width  / 2,
              radius - textPainter.height / 2),
        );
      }

      final markerImage = await recorder.endRecording().toImage(size, size);
      final byteData =
      await markerImage.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null && mounted) {
        setState(() {
          _markerIconCache[childId] =
              BitmapDescriptor.fromBytes(byteData.buffer.asUint8List());
        });
      }
    } catch (e) {
      debugPrint('Marker gen failed: $e');
      _markerIconCache[childId] =
          BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  BUILD
  // ──────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark    = Theme.of(context).brightness == Brightness.dark;
    final topPad    = MediaQuery.of(context).padding.top;
    final chipData  = _getSelectedChipData();
    final childName = _childDataCache[_selectedChildId]?['name'] as String? ?? '';

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          _buildMap(isDark),
          if (_isLoading) _buildMapShimmer(),
          // ── Action dock (top-right) — unchanged ─────────────────────────
          Positioned(
            top:   topPad + 12,
            right: 12,
            child: ActionDock(),
          ),
          // ── Branding + live status bar — top-left, aligned with ActionDock.
          //    No hard right edge so the expanded dropdown can grow naturally.
          if (!_isLoading && _selectedChildId != null)
            Positioned(
              top:  topPad + 12,
              left: 12,
              // Cap width so it never overlaps the ActionDock (≈104 px wide)
              right: 116,
              child: _LiveStatusBar(
                chipData:  chipData,
                childName: childName,
              ),
            ),
          _buildBottomSheet(context),
        ],
      ),
    );
  }

  Widget _buildMap(bool isDark) {
    return GoogleMap(
      initialCameraPosition: const CameraPosition(
        target:  LatLng(20.5937, 78.9629),
        zoom:    5.5,
        tilt:    55.0,   // 3-D perspective
        bearing: 30.0,   // slight north-east heading
      ),
      markers:             _markers,
      circles:             _circles,
      polylines:           _polylines,
      zoomControlsEnabled: false,
      myLocationEnabled:   false,
      compassEnabled:      false,
      mapToolbarEnabled:   false,
      padding:             const EdgeInsets.only(bottom: 350),
      onMapCreated: (controller) {
        _mapController.complete(controller);
        controller.setMapStyle(isDark ? _darkMapStyle : _lightMapStyle);
        setState(() => _isMapReady = true);
      },
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  BOTTOM SHEET
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildBottomSheet(BuildContext context) {
    final isDark       = Theme.of(context).brightness == Brightness.dark;
    final double bottomPadding = MediaQuery.of(context).padding.bottom + 60;

    final sheetBg    = isDark ? const Color(0xFF080F1E) : Colors.white;
    final labelColor = isDark ? const Color(0xFFE2EEFF) : const Color(0xFF0B1628);
    final mutedColor = isDark ? const Color(0xFF5A84B8) : const Color(0xFF5070A0);
    const accentCyan = Color(0xFF005BBB);
    const accentBlue = Color(0xFF003A8C);

    return DraggableScrollableSheet(
      controller:       _sheetController,
      initialChildSize: 0.40,
      minChildSize:     0.32,
      maxChildSize:     0.75,
      snap: true,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color:        sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border.all(color: accentCyan.withOpacity(isDark ? 0.28 : 0.35), width: 1.0),
            boxShadow: [
              BoxShadow(
                color:      accentBlue.withOpacity(isDark ? 0.45 : 0.15),
                blurRadius: 28,
                offset:     const Offset(0, -6),
              ),
              BoxShadow(
                color:      Colors.black.withOpacity(isDark ? 0.55 : 0.08),
                blurRadius: 20,
                offset:     const Offset(0, -3),
              ),
            ],
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            padding:    EdgeInsets.only(bottom: bottomPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 10),
                    height: 4, width: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      gradient: LinearGradient(colors: [
                        accentBlue.withOpacity(0.0),
                        accentCyan.withOpacity(0.75),
                        accentBlue.withOpacity(0.0),
                      ]),
                    ),
                  ),
                ),
                // Title
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(children: [
                    Container(
                      width: 32, height: 32,
                      decoration: BoxDecoration(
                        shape:  BoxShape.circle,
                        color:  accentCyan.withOpacity(0.14),
                        border: Border.all(color: accentCyan.withOpacity(0.30), width: 1),
                      ),
                      child: const Icon(Icons.radar_rounded, size: 16, color: Color(0xFF5A9BFF)),
                    ),
                    const SizedBox(width: 10),
                    Text('Details',
                        style: TextStyle(color: labelColor, fontSize: 20, fontWeight: FontWeight.bold)),
                  ]),
                ),
                const SizedBox(height: 14),
                // Chip row
                SizedBox(height: 104, child: _buildChildChipRow()),
                const SizedBox(height: 10),
                // Glow divider
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        accentBlue.withOpacity(0.0),
                        accentCyan.withOpacity(0.50),
                        accentBlue.withOpacity(0.0),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // Actions
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _childDocs.isEmpty
                      ? Center(child: Text('No devices connected.',
                      style: TextStyle(color: mutedColor, fontSize: 14)))
                      : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('DEVICE OPTIONS',
                          style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700,
                            color: mutedColor, letterSpacing: 1.4,
                          )),
                      const SizedBox(height: 12),
                      _buildActionList(context, _selectedChildId ?? '', _selectedChipId!),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  CHIP ROW
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildChildChipRow() {
    if (_isLoading) {
      return ListView.builder(
        scrollDirection: Axis.horizontal,
        padding:         const EdgeInsets.symmetric(horizontal: 20),
        itemCount:       4,
        itemBuilder:     (_, __) => _chipShimmer(isFullCard: true),
      );
    }
    if (_childDocs.isEmpty) return const SizedBox.shrink();

    return ListView.builder(
      controller:      _chipRowScrollController,
      scrollDirection: Axis.horizontal,
      padding:         const EdgeInsets.symmetric(horizontal: 20),
      itemCount:       _childDocs.length,
      itemBuilder: (context, index) {
        final chipDoc         = _childDocs[index];
        final chipData        = chipDoc.data() as Map<String, dynamic>;
        final childId         = chipData['child_id'];
        final currentChipDocId = chipData['doc_id'];
        final isSelected      = _selectedChildId == childId;
        final hasDetails      = _childDataCache.containsKey(childId);

        if (!hasDetails) {
          return _buildCardSkeleton(
              context, isSelected, chipData, childId, currentChipDocId);
        }

        final childData  = _childDataCache[childId]!;
        final name       = childData['name']      ?? 'Unknown';
        final photoUrl   = childData['photo_url'] ?? '';
        final lat        = (chipData['lat']           as num?)?.toDouble();
        final lng        = (chipData['lng']           as num?)?.toDouble();
        final battery    = (chipData['battery_level'] as num?)?.toInt() ?? 0;
        final isCharging = chipData['charging']       ?? false;
        final speed      = (chipData['speed']         as num?)?.toInt() ?? 0;
        final address    = _addressCache[childId] ?? 'Locating...';

        return _buildActualChildCard(
          context, childId, currentChipDocId,
          isSelected, name, photoUrl,
          lat, lng, battery, isCharging, speed, address,
        );
      },
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  CHILD CARD (unchanged)
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildActualChildCard(
      BuildContext context,
      String childId, String currentChipDocId,
      bool isSelected,
      String name, String photoUrl,
      double? lat, double? lng,
      int batteryLevel, bool isCharging,
      int speed, String address,
      ) {
    // ── Theme-aware palette ────────────────────────────────────────────────
    final isDark       = Theme.of(context).brightness == Brightness.dark;
    final cardBg       = isDark ? const Color(0xFF0B1628) : Colors.white;
    final labelColor   = isDark ? const Color(0xFFE2EEFF) : const Color(0xFF0B1628);
    final mutedColor   = isDark ? const Color(0xFF5A84B8) : const Color(0xFF5070A0);
    final accentCyan   = isDark ? const Color(0xFF005BBB) : const Color(0xFF1A6FD4);
    const accentBlue   = Color(0xFF003A8C);
    const selectedGlow = Color(0xFF3A7FFF);

    Color batteryColor = const Color(0xFF34C759);
    if (batteryLevel <= 20)      batteryColor = const Color(0xFFFF3B30);
    else if (batteryLevel <= 50) batteryColor = const Color(0xFFFF9F0A);

    final borderColor = isCharging
        ? const Color(0xFFFFB340)
        : isSelected
        ? selectedGlow
        : accentCyan.withOpacity(0.25);
    final borderWidth = (isCharging || isSelected) ? 1.5 : 1.0;

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedChildId = childId;
            _selectedChipId  = currentChipDocId;
          });
          _focusOnChild(lat, lng);
          _scrollToSelectedChip(childId);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width:   224,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color:        cardBg,
            borderRadius: BorderRadius.circular(20),
            border:       Border.all(color: borderColor, width: borderWidth),
            boxShadow: isSelected
                ? [BoxShadow(color: selectedGlow.withOpacity(0.25), blurRadius: 14, offset: const Offset(0, 4))]
                : isCharging
                ? [BoxShadow(color: const Color(0xFFFFB340).withOpacity(0.20), blurRadius: 12, offset: const Offset(0, 3))]
                : [],
          ),
          child: Row(children: [

            // ── Avatar with ring + badges ──────────────────────────────
            Stack(children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isCharging
                        ? const Color(0xFFFFB340)
                        : isSelected
                        ? selectedGlow.withOpacity(0.60)
                        : accentCyan.withOpacity(0.35),
                    width: 2,
                  ),
                  boxShadow: isSelected || isCharging
                      ? [BoxShadow(
                      color: (isCharging ? const Color(0xFFFFB340) : selectedGlow).withOpacity(0.30),
                      blurRadius: 8)]
                      : [],
                ),
                child: CircleAvatar(
                  radius:          22,
                  backgroundColor: accentBlue.withOpacity(0.30),
                  backgroundImage: photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                  child: photoUrl.isEmpty
                      ? Icon(Icons.person_rounded, color: mutedColor, size: 22)
                      : null,
                ),
              ),
              // Charging bolt
              if (isCharging)
                Positioned(
                  right: -2, bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                        color: Color(0xFFFFB340), shape: BoxShape.circle),
                    child: const Icon(Icons.bolt, color: Color(0xFF080F1E), size: 11),
                  ),
                ),
              // Online dot
              Positioned(
                right: -1, top: -1,
                child: Container(
                  width: 9, height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF34C759),
                    border: Border.all(color: cardBg, width: 1.5),
                    boxShadow: [BoxShadow(color: const Color(0xFF34C759).withOpacity(0.50), blurRadius: 4)],
                  ),
                ),
              ),
            ]),

            const SizedBox(width: 11),

            // ── Info column ────────────────────────────────────────────
            Expanded(
              child: Column(
                mainAxisAlignment:  MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // Name + battery
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: labelColor, fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                      Row(children: [
                        Text('$batteryLevel%',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: batteryColor)),
                        const SizedBox(width: 2),
                        Icon(
                          isCharging
                              ? Icons.battery_charging_full_rounded
                              : batteryLevel <= 20
                              ? Icons.battery_alert_rounded
                              : Icons.battery_std_rounded,
                          size: 13, color: batteryColor,
                        ),
                      ]),
                    ],
                  ),
                  const SizedBox(height: 5),

                  // Speed / charging pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: (isCharging
                          ? const Color(0xFFFFB340)
                          : speed > 2
                          ? const Color(0xFF3A7FFF)
                          : mutedColor)
                          .withOpacity(0.14),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: (isCharging
                            ? const Color(0xFFFFB340)
                            : speed > 2
                            ? const Color(0xFF3A7FFF)
                            : mutedColor)
                            .withOpacity(0.30),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isCharging
                              ? Icons.bolt
                              : speed > 2
                              ? Icons.directions_run_rounded
                              : Icons.my_location_rounded,
                          size: 9,
                          color: isCharging
                              ? const Color(0xFFFFB340)
                              : speed > 2
                              ? const Color(0xFF3A7FFF)
                              : mutedColor,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          isCharging ? 'Charging' : speed > 2 ? '$speed km/h' : 'Stationary',
                          style: TextStyle(
                            fontSize: 9, fontWeight: FontWeight.w600,
                            color: isCharging
                                ? const Color(0xFFFFB340)
                                : speed > 2
                                ? const Color(0xFF3A7FFF)
                                : mutedColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),

                  // Address
                  Row(children: [
                    Icon(Icons.location_on_rounded, size: 9, color: accentCyan.withOpacity(0.70)),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 9, color: mutedColor.withOpacity(0.80))),
                    ),
                  ]),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildCardSkeleton(BuildContext context, bool isSelected,
      Map<String, dynamic> chipData, String childId, String chipDocId) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lat = (chipData['lat'] as num?)?.toDouble();
    final lng = (chipData['lng'] as num?)?.toDouble();

    final cardBg       = isDark ? const Color(0xFF0B1628) : Colors.white;
    final borderColor  = isDark
        ? const Color(0xFF005BBB).withOpacity(0.22)
        : const Color(0xFF1A6FD4).withOpacity(0.18);
    final shimmerBase  = isDark ? const Color(0xFF122040) : Colors.grey.shade200;
    final shimmerHigh  = isDark ? const Color(0xFF1E3A6A) : Colors.grey.shade50;
    final avatarBg     = isDark ? const Color(0xFF1A3060) : Colors.grey.shade200;
    final barBg        = isDark ? const Color(0xFF1A3060) : Colors.grey.shade200;

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedChildId = childId;
            _selectedChipId  = chipDocId;
          });
          _focusOnChild(lat, lng);
          _scrollToSelectedChip(childId);
        },
        child: Container(
          width:   224,
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color:        cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Shimmer.fromColors(
            baseColor:      shimmerBase,
            highlightColor: shimmerHigh,
            child: Row(children: [
              CircleAvatar(radius: 22, backgroundColor: avatarBg),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment:  MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 10, width: 80,
                        decoration: BoxDecoration(color: barBg, borderRadius: BorderRadius.circular(4))),
                    const SizedBox(height: 7),
                    Container(height: 8, width: 50,
                        decoration: BoxDecoration(color: barBg, borderRadius: BorderRadius.circular(4))),
                    const SizedBox(height: 7),
                    Container(height: 8, width: 110,
                        decoration: BoxDecoration(color: barBg, borderRadius: BorderRadius.circular(4))),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  ACTION LIST  (added Get Directions)
  // ──────────────────────────────────────────────────────────────────────────

  Widget _buildActionList(
      BuildContext context, String childIdx, String docref) {
    void handleActionTap(String label) {
      if (childIdx.isEmpty) return;

      switch (label) {
        case 'Add Geofence':
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => GeofenceManagerScreen(
                documentReferenceId: docref),
          ));
          break;

        case 'Dashboard':
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => ChildDashboardScreen(childId: childIdx),
          ));
          break;

        case 'Settings':
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => ChildSettingsScreen(childId: childIdx),
          ));
          break;

        case 'Share Location':
          _shareChildLocation(childIdx);
          break;

        case 'Get Directions':
          final chip = _getSelectedChipData();
          _openDirections(
            (chip?['lat'] as num?)?.toDouble(),
            (chip?['lng'] as num?)?.toDouble(),
          );
          break;

        default:
          debugPrint('Unhandled action: $label');
      }
    }

    final actions = [
      {
        'icon':  Icons.add_location_alt_rounded,
        'label': 'Add Geofence',
        'color': Colors.purpleAccent,
      },
      {
        'icon':  Icons.directions_rounded,
        'label': 'Get Directions',
        'color': Colors.lightBlueAccent,
      },
      {
        'icon':  Icons.dashboard_rounded,
        'label': 'Dashboard',
        'color': Colors.blueAccent,
      },
      {
        'icon':  Icons.settings_rounded,
        'label': 'Settings',
        'color': Colors.grey,
      },
      {
        'icon':  Icons.share_location_rounded,
        'label': 'Share Location',
        'color': Colors.tealAccent,
      },
    ];

    return Column(
      children: actions.map((action) => AggressiveActionTile(
        icon:  action['icon']  as IconData,
        label: action['label'] as String,
        onTap: () => handleActionTap(action['label'] as String),
      )).toList(),
    );
  }

  // ──────────────────────────────────────────────────────────────────────────
  //  HELPERS
  // ──────────────────────────────────────────────────────────────────────────

  Widget _chipShimmer({bool isFullCard = false}) {
    final isDark       = Theme.of(context).brightness == Brightness.dark;
    final shimmerBase  = isDark ? const Color(0xFF122040) : Colors.grey.shade200;
    final shimmerHigh  = isDark ? const Color(0xFF1E3A6A) : Colors.grey.shade50;
    final cardBg       = isDark ? const Color(0xFF0B1628) : Colors.white;

    if (isFullCard) {
      return Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Shimmer.fromColors(
          baseColor:      shimmerBase,
          highlightColor: shimmerHigh,
          child: Container(
            width: 224,
            decoration: BoxDecoration(
              color:        cardBg,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
      );
    }
    return Shimmer.fromColors(
      baseColor:      shimmerBase,
      highlightColor: shimmerHigh,
      child: Container(
        width:  60, height: 60,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(color: cardBg, shape: BoxShape.circle),
      ),
    );
  }

  Widget _buildMapShimmer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Positioned.fill(
      child: Container(
        color: isDark ? const Color(0xFF080F1E) : Colors.white,
        child: Center(
          child: CircularProgressIndicator(
            color: isDark ? const Color(0xFF005BBB) : const Color(0xFF1A6FD4),
          ),
        ),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
//  MAP STYLES  (unchanged)
// ─────────────────────────────────────────────────────────────────────────────

const String _darkMapStyle = '''
[
  {"elementType":"geometry","stylers":[{"color":"#242f3e"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#746855"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#242f3e"}]},
  {"featureType":"administrative.locality","elementType":"labels.text.fill","stylers":[{"color":"#d59563"}]},
  {"featureType":"poi","elementType":"labels.text.fill","stylers":[{"color":"#d59563"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#263c3f"}]},
  {"featureType":"poi.park","elementType":"labels.text.fill","stylers":[{"color":"#6b9a76"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#38414e"}]},
  {"featureType":"road","elementType":"geometry.stroke","stylers":[{"color":"#212a37"}]},
  {"featureType":"road","elementType":"labels.text.fill","stylers":[{"color":"#9ca5b3"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#746855"}]},
  {"featureType":"road.highway","elementType":"geometry.stroke","stylers":[{"color":"#1f2835"}]},
  {"featureType":"road.highway","elementType":"labels.text.fill","stylers":[{"color":"#f3d19c"}]},
  {"featureType":"transit","elementType":"geometry","stylers":[{"color":"#2f3948"}]},
  {"featureType":"transit.station","elementType":"labels.text.fill","stylers":[{"color":"#d59563"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#17263c"}]},
  {"featureType":"water","elementType":"labels.text.fill","stylers":[{"color":"#515c6d"}]},
  {"featureType":"water","elementType":"labels.text.stroke","stylers":[{"color":"#17263c"}]}
]
''';

const String _lightMapStyle = '[]';