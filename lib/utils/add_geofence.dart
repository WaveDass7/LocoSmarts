// add_geofence_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AddGeofenceScreen extends StatefulWidget {
  final String documentReferenceId;

  const AddGeofenceScreen({
    super.key,
    required this.documentReferenceId, double? initialLat, double? initialLng,
  });

  @override
  State<AddGeofenceScreen> createState() =>
      _AddGeofenceScreenState();
}

class _AddGeofenceScreenState extends State<AddGeofenceScreen> {
  final Completer<GoogleMapController> _controller =
  Completer();

  LatLng _center = const LatLng(20.5937, 78.9629);
  double _radiusKm = 1.0;

  void _onCameraMove(CameraPosition position) {
    _center = position.target;
  }

  Future<void> _saveGeofence() async {
    final id =
        "gf_${DateTime.now().millisecondsSinceEpoch}";

    await FirebaseFirestore.instance
        .collection("chip_details")
        .doc(widget.documentReferenceId)
        .set({
      "geofences": {
        id: {
          "latitude": _center.latitude,
          "longitude": _center.longitude,
          "radiusKm": _radiusKm,
          "createdAt": FieldValue.serverTimestamp(),
        }
      }
    }, SetOptions(merge: true));

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Create Geofence"),
        elevation: 0,
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _center,
              zoom: 14,
            ),
            onMapCreated: (controller) =>
                _controller.complete(controller),
            onCameraMove: _onCameraMove,
            circles: {
              Circle(
                circleId: const CircleId("preview"),
                center: _center,
                radius: _radiusKm * 1000,
                strokeWidth: 2,
                strokeColor:
                theme.colorScheme.primary,
                fillColor: theme.colorScheme.primary
                    .withOpacity(0.2),
              )
            },
            myLocationEnabled: true,
          ),

          // Center Pin (Fixed)
          const Center(
            child: Icon(
              Icons.location_on,
              size: 40,
              color: Colors.red,
            ),
          ),

          // Radius Slider Panel
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                boxShadow: const [
                  BoxShadow(
                    blurRadius: 10,
                    color: Colors.black26,
                  )
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Radius: ${_radiusKm.toStringAsFixed(1)} KM",
                    style: theme.textTheme.titleMedium,
                  ),
                  Slider(
                    value: _radiusKm,
                    min: 0.1,
                    max: 5,
                    divisions: 49,
                    label: "${_radiusKm.toStringAsFixed(1)} KM",
                    onChanged: (value) {
                      setState(() {
                        _radiusKm = value;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _saveGeofence,
                      child:
                      const Text("Save Geofence"),
                    ),
                  )
                ],
              ),
            ),
          )
        ],
      ),
    );
  }
}
