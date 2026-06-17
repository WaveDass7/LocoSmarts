import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:geocoding/geocoding.dart';

enum TimeFilter { today, lastWeek, lastMonth, lastYear }

class ChildDashboardScreen extends StatefulWidget {
  final String childId;

  const ChildDashboardScreen({
    super.key,
    required this.childId,
  });

  @override
  State<ChildDashboardScreen> createState() => _ChildDashboardScreenState();
}

class _ChildDashboardScreenState extends State<ChildDashboardScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  GoogleMapController? _mapController;
  TimeFilter _selectedFilter = TimeFilter.today;

  final Map<String, String> _addressCache = {};

  // ============================================================
  // CORRECT DATE RANGE (ROLLING WINDOWS)
  // ============================================================

  DateTimeRange _rangeForFilter(TimeFilter filter) {
    final now = DateTime.now();

    switch (filter) {
      case TimeFilter.today:
        final start = DateTime(now.year, now.month, now.day);
        return DateTimeRange(start: start, end: now);

      case TimeFilter.lastWeek:
        return DateTimeRange(
          start: now.subtract(const Duration(days: 7)),
          end: now,
        );

      case TimeFilter.lastMonth:
        return DateTimeRange(
          start: now.subtract(const Duration(days: 30)),
          end: now,
        );

      case TimeFilter.lastYear:
        return DateTimeRange(
          start: now.subtract(const Duration(days: 365)),
          end: now,
        );
    }
  }

  Stream<QuerySnapshot> _historyStream() {
    final range = _rangeForFilter(_selectedFilter);

    return _firestore
        .collection('child_history')
        .where('child_id', isEqualTo: widget.childId)
        .where('captured_at',
        isGreaterThanOrEqualTo: Timestamp.fromDate(range.start))
        .where('captured_at',
        isLessThanOrEqualTo: Timestamp.fromDate(range.end))
        .orderBy('captured_at', descending: true)
        .snapshots();
  }

  // ============================================================
  // HELPERS
  // ============================================================

  double _toDouble(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  double _safeBattery(dynamic v) => _toDouble(v).clamp(0, 100);

  Future<String> _resolveAddress(double lat, double lng) async {
    final key = "$lat,$lng";
    if (_addressCache.containsKey(key)) return _addressCache[key]!;

    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);
      final p = placemarks.first;
      final address = "${p.subLocality ?? ''}, ${p.locality ?? ''}";
      _addressCache[key] = address;
      return address;
    } catch (_) {
      return "Unknown area";
    }
  }

  void _focusOn(LatLng target) {
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: target, zoom: 16),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Child Dashboard")),
      body: Column(
        children: [
          _buildFilterBar(),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _historyStream(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Center(child: Text("No data"));
                }

                final latest =
                docs.first.data() as Map<String, dynamic>;

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildLiveCard(latest),
                    const SizedBox(height: 20),
                    _buildMapSection(docs),
                    const SizedBox(height: 20),
                    _buildMovementList(docs),
                    const SizedBox(height: 24),
                    _buildSpeedSection(docs),
                    const SizedBox(height: 24),
                    _buildBatterySection(docs),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FILTER BAR
  // ============================================================

  Widget _buildFilterBar() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 8,
        children: TimeFilter.values.map((f) {
          return ChoiceChip(
            label: Text(_label(f)),
            selected: _selectedFilter == f,
            onSelected: (selected) {
              if (selected) {
                setState(() => _selectedFilter = f);
              }
            },
          );
        }).toList(),
      ),
    );
  }

  String _label(TimeFilter f) {
    switch (f) {
      case TimeFilter.today:
        return "Today";
      case TimeFilter.lastWeek:
        return "Last 7 Days";
      case TimeFilter.lastMonth:
        return "Last 30 Days";
      case TimeFilter.lastYear:
        return "Last 365 Days";
    }
  }

  // ============================================================
  // LIVE CARD
  // ============================================================

  Widget _buildLiveCard(Map<String, dynamic> data) {
    final speed = _toDouble(data['speed']);
    final battery = _safeBattery(data['battery_level']);
    final time =
    (data['captured_at'] as Timestamp).toDate();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            SizedBox(
              height: 60,
              width: 60,
              child: CircularProgressIndicator(
                value: battery / 100,
              ),
            ),
            const SizedBox(width: 16),
            Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text("${speed.toStringAsFixed(1)} km/h",
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
                Text(DateFormat(
                    "dd MMM yyyy • hh:mm a")
                    .format(time)),
              ],
            )
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MAP
  // ============================================================

  Widget _buildMapSection(List<QueryDocumentSnapshot> docs) {
    final points = docs.map((e) {
      final d = e.data() as Map<String, dynamic>;
      return LatLng(
        _toDouble(d['lat']),
        _toDouble(d['lng']),
      );
    }).toList().reversed.toList();

    return SizedBox(
      height: 280,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: GoogleMap(
          initialCameraPosition:
          CameraPosition(target: points.last, zoom: 14),
          onMapCreated: (c) => _mapController = c,
          zoomGesturesEnabled: true,
          scrollGesturesEnabled: true,
          rotateGesturesEnabled: true,
          tiltGesturesEnabled: true,
          gestureRecognizers: {
            Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
            ),
          },
          polylines: {
            Polyline(
              polylineId: const PolylineId("route"),
              points: points,
              width: 4,
            )
          },
        ),
      ),
    );
  }

  // ============================================================
  // MOVEMENT LIST
  // ============================================================

  Widget _buildMovementList(List<QueryDocumentSnapshot> docs) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Recent Movement",
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        ...docs.take(6).map((e) {
          final d = e.data() as Map<String, dynamic>;
          final lat = _toDouble(d['lat']);
          final lng = _toDouble(d['lng']);
          final point = LatLng(lat, lng);

          return FutureBuilder<String>(
            future: _resolveAddress(lat, lng),
            builder: (context, snap) {
              return ListTile(
                onTap: () => _focusOn(point),
                title: Text(snap.data ?? "Resolving..."),
                subtitle: Text(
                    "${_toDouble(d['speed']).toStringAsFixed(1)} km/h • ${DateFormat("hh:mm a").format((d['captured_at'] as Timestamp).toDate())}"),
              );
            },
          );
        })
      ],
    );
  }

  // ============================================================
  // SPEED SECTION (WITH HEADER)
  // ============================================================

  Widget _buildSpeedSection(List<QueryDocumentSnapshot> docs) {
    final speeds = docs.reversed
        .map((e) =>
        _toDouble((e.data() as Map)['speed']))
        .toList();

    final avg =
        speeds.reduce((a, b) => a + b) / speeds.length;
    final max =
    speeds.reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Speed Analytics",
            style: Theme.of(context)
                .textTheme
                .titleLarge),
        const SizedBox(height: 6),
        Text(
            "Average: ${avg.toStringAsFixed(1)} km/h • Max: ${max.toStringAsFixed(1)} km/h"),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: LineChart(
            LineChartData(
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(show: false),
              lineBarsData: [
                LineChartBarData(
                  isCurved: true,
                  spots: List.generate(
                      speeds.length,
                          (i) => FlSpot(
                          i.toDouble(),
                          speeds[i])),
                )
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // BATTERY SECTION (WITH HEADER)
  // ============================================================

  Widget _buildBatterySection(List<QueryDocumentSnapshot> docs) {
    final battery = docs.reversed
        .map((e) => _safeBattery(
        (e.data() as Map)['battery_level']))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Battery Analytics",
            style: Theme.of(context)
                .textTheme
                .titleLarge),
        const SizedBox(height: 6),
        const Text("Battery level trend over selected range"),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: LineChart(
            LineChartData(
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(show: false),
              lineBarsData: [
                LineChartBarData(
                  isCurved: true,
                  spots: List.generate(
                      battery.length,
                          (i) => FlSpot(
                          i.toDouble(),
                          battery[i])),
                )
              ],
            ),
          ),
        ),
      ],
    );
  }
}
