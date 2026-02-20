import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class AccidentMapPage extends StatefulWidget {
  final Map<String, dynamic> accident;
  final String ambulanceId;   // DB row id (uuid / int)
  final String ambulanceAmbId; // AMB101 etc.
  final VoidCallback onAccepted;

  const AccidentMapPage({
    super.key,
    required this.accident,
    required this.ambulanceId,
    required this.ambulanceAmbId,
    required this.onAccepted,
  });

  @override
  State<AccidentMapPage> createState() => _AccidentMapPageState();
}

class _AccidentMapPageState extends State<AccidentMapPage> {
  LatLng? _currentPosition;
  bool _loadingPosition = true;
  bool _accepting = false;

  final supabase = Supabase.instance.client;

  late final LatLng _destination = LatLng(
    (widget.accident['latitude'] as num).toDouble(),
    (widget.accident['longitude'] as num).toDouble(),
  );

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      setState(() {
        _currentPosition = LatLng(pos.latitude, pos.longitude);
        _loadingPosition = false;
      });
    } catch (_) {
      setState(() => _loadingPosition = false);
    }
  }

  Future<void> _accept() async {
    setState(() => _accepting = true);
    try {
      await supabase
          .from('accidents')
          .update({'ambu_id': widget.ambulanceAmbId})
          .eq('id', widget.accident['id']);

      widget.onAccepted();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Accident accepted! Proceed to location.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      _showSnack('Error accepting: $e');
      setState(() => _accepting = false);
    }
  }

  void _reject() {
    Navigator.pop(context);
  }

  void _openInMaps() async {
    final lat = _destination.latitude;
    final lng = _destination.longitude;
    final uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving');
    if (await canLaunchUrl(uri)) launchUrl(uri);
  }

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final location = widget.accident['location'] ?? 'Accident Location';

    return Scaffold(
      appBar: AppBar(
        title: Text(location,
            style: const TextStyle(fontSize: 15)),
        backgroundColor: const Color(0xFFE53935),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new),
            onPressed: _openInMaps,
            tooltip: 'Open in Google Maps',
          )
        ],
      ),
      body: Stack(
        children: [
          // Map
          _loadingPosition
              ? const Center(child: CircularProgressIndicator())
              : FlutterMap(
                  options: MapOptions(
                    center: _destination,
                    zoom: 14,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.ieras.ambulance',
                    ),
                    MarkerLayer(
                      markers: [
                        // Destination marker (red)
                        Marker(
                          point: _destination,
                          width: 50,
                          height: 50,
                          child: const Icon(
                            Icons.location_pin,
                            color: Colors.red,
                            size: 48,
                          ),
                        ),
                        // Current position marker (blue)
                        if (_currentPosition != null)
                          Marker(
                            point: _currentPosition!,
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.local_shipping_rounded,
                              color: Colors.blue,
                              size: 36,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),

          // Info + buttons panel at bottom
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 10,
                  )
                ],
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded,
                          color: Color(0xFFE53935)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          location,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Lat: ${_destination.latitude.toStringAsFixed(6)}'
                    '   Lng: ${_destination.longitude.toStringAsFixed(6)}',
                    style: const TextStyle(
                        fontSize: 13, color: Colors.grey),
                  ),
                  if (_currentPosition != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Distance: ${_calcDistance()} km away',
                      style: const TextStyle(
                          fontSize: 13, color: Colors.blueGrey),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      // Reject
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.close),
                          label: const Text('Reject',
                              style: TextStyle(fontSize: 15)),
                          onPressed: _accepting ? null : _reject,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Accept
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: _accepting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.check),
                          label: const Text('Accept & Respond',
                              style: TextStyle(fontSize: 15)),
                          onPressed: _accepting ? null : _accept,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _calcDistance() {
    if (_currentPosition == null) return '—';
    final d = Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      _destination.latitude,
      _destination.longitude,
    );
    return (d / 1000).toStringAsFixed(2);
  }
}