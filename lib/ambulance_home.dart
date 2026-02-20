import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'session_manager.dart';
import 'login_page.dart';
import 'accident_map_page.dart';

class AmbulanceHome extends StatefulWidget {
  final Map<String, dynamic> ambulance;
  const AmbulanceHome({super.key, required this.ambulance});

  @override
  State<AmbulanceHome> createState() => _AmbulanceHomeState();
}

class _AmbulanceHomeState extends State<AmbulanceHome> {
  StreamSubscription<Position>? _positionSub;
  List<Map<String, dynamic>> _accidents = [];
  bool _loadingAccidents = true;
  Timer? _refreshTimer;

  final supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _startLocationTracking();
    _fetchAccidents();
    // Refresh accidents every 15 seconds
    _refreshTimer = Timer.periodic(
        const Duration(seconds: 15), (_) => _fetchAccidents());
  }

  // ── Location tracking ──────────────────────────────────────────────────────

  Future<void> _startLocationTracking() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) return;

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((pos) async {
      try {
        await supabase.from('ambulances').update({
          'location_lat': pos.latitude,
          'location_lng': pos.longitude,
        }).eq('id', widget.ambulance['id']);
      } catch (_) {}
    });
  }

  // ── Accidents ──────────────────────────────────────────────────────────────

  Future<void> _fetchAccidents() async {
  try {
    final rows = await supabase
        .from('accidents')
        .select()
        .filter('authorized_by', 'not.is', null)   // authorized_by must be set
        .filter('ambu_id', 'is', null)       // ambu_id must be unassigned
        .order('timestamp', ascending: false, nullsFirst: false);

    if (mounted) {
      setState(() {
        _accidents = List<Map<String, dynamic>>.from(rows);
        _loadingAccidents = false;
      });
    }
  } catch (e) {
    print("Accident fetch error: $e");  //-- Log error for debugging
    if (mounted) setState(() => _loadingAccidents = false);
  }
}

  // ── Logout ─────────────────────────────────────────────────────────────────

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await SessionManager.clearSession();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginPage()),
          (_) => false,
        );
      }
    }
  }

  // ── UI ─────────────────────────────────────────────────────────────────────

  @override
  void dispose() {
    _positionSub?.cancel();
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFE53935),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.ambulance['name'] ?? 'Ambulance',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              widget.ambulance['amb_id'] ?? '',
              style:
                  const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _loadingAccidents = true);
              _fetchAccidents();
            },
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status bar
          Container(
            width: double.infinity,
            color: const Color(0xFFE53935).withOpacity(0.08),
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Live location tracking active',
                  style: TextStyle(
                      fontSize: 13, color: Colors.green,
                      fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Active Accidents',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (!_loadingAccidents)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: _accidents.isEmpty
                          ? Colors.green
                          : const Color(0xFFE53935),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_accidents.length}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: _loadingAccidents
                ? const Center(child: CircularProgressIndicator())
                : _accidents.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline,
                                size: 64,
                                color: Colors.green.withOpacity(0.6)),
                            const SizedBox(height: 12),
                            const Text(
                              'No active accidents',
                              style: TextStyle(
                                  fontSize: 16, color: Colors.grey),
                            ),
                            const Text(
                              'All clear — no unassigned accidents.',
                              style: TextStyle(
                                  fontSize: 13, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _fetchAccidents,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 4),
                          itemCount: _accidents.length,
                          itemBuilder: (_, i) =>
                              _AccidentCard(
                            accident: _accidents[i],
                            onTap: () => _openAccidentMap(_accidents[i]),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  void _openAccidentMap(Map<String, dynamic> accident) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AccidentMapPage(
          accident: accident,
          ambulanceId: widget.ambulance['id'],
          ambulanceAmbId: widget.ambulance['amb_id'],
          onAccepted: _fetchAccidents,
        ),
      ),
    );
  }
}

// ── Accident Card Widget ────────────────────────────────────────────────────

class _AccidentCard extends StatelessWidget {
  final Map<String, dynamic> accident;
  final VoidCallback onTap;

  const _AccidentCard({required this.accident, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final location = accident['location'] ?? 'Unknown location';
    final lat = accident['latitude']?.toString() ?? '-';
    final lng = accident['longitude']?.toString() ?? '-';
    final createdAt = accident['timestamp'] != null
        ? DateTime.tryParse(accident['timestamp'])
        : null;

    return GestureDetector(
      onTap: onTap,
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
        elevation: 3,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: const Border(
              left: BorderSide(color: Color(0xFFE53935), width: 4),
            ),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Color(0xFFE53935), size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      location,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'UNASSIGNED',
                      style: TextStyle(
                          fontSize: 10,
                          color: Colors.orange,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined,
                      size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    'Lat: $lat,  Lng: $lng',
                    style: const TextStyle(
                        fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              if (createdAt != null) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.access_time,
                        size: 14, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      _formatTime(createdAt),
                      style: const TextStyle(
                          fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text(
                    'Tap to view on map',
                    style:
                        TextStyle(fontSize: 12, color: Color(0xFFE53935)),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_ios,
                      size: 12, color: Color(0xFFE53935)),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}