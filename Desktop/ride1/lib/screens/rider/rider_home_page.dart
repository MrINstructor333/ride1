// lib/screens/rider/rider_home_page.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../constants/routes.dart';

class RiderHomePage extends StatefulWidget {
  static const route = AppRoutes.riderHome;
  const RiderHomePage({super.key});

  @override
  State<RiderHomePage> createState() => _RiderHomePageState();
}

class _RiderHomePageState extends State<RiderHomePage> {
  LatLng? myPos;
  LatLng? destination;
  double accuracy = 0;
  List<Map<String, dynamic>> nearby = [];
  final mapController = MapController();
  final TextEditingController _destinationController = TextEditingController();
  Map<String, dynamic>? fareEstimate;
  bool _isLoadingFare = false;

  @override
  void initState() {
    super.initState();
    _initGps();
  }

  @override
  void dispose() {
    _destinationController.dispose();
    super.dispose();
  }

  Future<void> _initGps() async {
    final perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      await Geolocator.requestPermission();
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best),
    );
    setState(() {
      myPos = LatLng(pos.latitude, pos.longitude);
      accuracy = pos.accuracy;
    });
    await _fetchNearby();
  }

  Future<void> _fetchNearby() async {
    if (myPos == null) return;
    final uri = Uri.parse(
      'http://localhost:8000/rider/nearby-drivers?lat=${myPos!.latitude}&lng=${myPos!.longitude}&radius=50&accuracy=$accuracy',
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';

      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        setState(() {
          nearby = List<Map<String, dynamic>>.from(data['drivers'] as List);
        });
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Nearby error: ${res.body}')));
      }
    } catch (e) {
      // ignore: use_build_context_synchronously
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Nearby error: $e')));
    }
  }

  Future<void> _getFareEstimate() async {
    if (myPos == null || destination == null) return;

    setState(() => _isLoadingFare = true);

    try {
      final uri = Uri.parse('http://localhost:8000/rider/fare-estimate');
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';

      final res = await http.post(
        uri,
        headers: {'Authorization': 'Bearer $token'},
        body: {
          'pickup_lat': myPos!.latitude.toString(),
          'pickup_lng': myPos!.longitude.toString(),
          'dest_lat': destination!.latitude.toString(),
          'dest_lng': destination!.longitude.toString(),
        },
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        setState(() {
          fareEstimate = data['estimate'];
          _isLoadingFare = false;
        });
      } else {
        setState(() => _isLoadingFare = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fare estimate error: ${res.body}')),
        );
      }
    } catch (e) {
      setState(() => _isLoadingFare = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Fare estimate error: $e')));
      }
    }
  }

  Future<void> _requestRide() async {
    if (myPos == null) return;

    // If no destination set, use current location as destination (short trip)
    final destLat = destination?.latitude ?? myPos!.latitude;
    final destLng = destination?.longitude ?? myPos!.longitude;

    final uri = Uri.parse('http://localhost:8000/rider/request-ride');
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id') ?? 'rider_demo_1';
      final token = prefs.getString('auth_token') ?? '';

      final res = await http.post(
        uri,
        headers: {'Authorization': 'Bearer $token'},
        body: {
          'rider_id': userId,
          'pickup_lat': myPos!.latitude.toString(),
          'pickup_lng': myPos!.longitude.toString(),
          'dest_lat': destLat.toString(),
          'dest_lng': destLng.toString(),
          'accuracy': accuracy.toString(),
        },
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        final rideId = data['id'];
        final eta = data['eta_min'];
        if (!mounted) return;
        Navigator.pushNamed(
          context,
          AppRoutes.rideStatus,
          arguments: {'rideId': rideId, 'eta': eta, 'ride': data},
        );
      } else {
        final body = res.body;
        String msg = 'Request error: $body';
        if (body.contains('no_driver_nearby')) {
          msg =
              'No driver within 50–100 m. We\'ll notify you when one is near (future feature).';
        } else if (body.contains('gps_accuracy_exceeded')) {
          msg =
              'GPS accuracy too low. Please move to open area or wait for better signal.';
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Request error: $e')));
    }
  }

  Future<void> _selectDestination() async {
    // Show destination input dialog
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Destination'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _destinationController,
              decoration: const InputDecoration(
                hintText: 'Enter destination address',
                prefixIcon: Icon(Icons.location_on),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Or tap on the map to set destination',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              // For now, set a dummy destination near current location
              if (myPos != null) {
                setState(() {
                  destination = LatLng(
                    myPos!.latitude + 0.01,
                    myPos!.longitude + 0.01,
                  );
                  _destinationController.text = 'Nearby Destination';
                });
                _getFareEstimate();
              }
              Navigator.pop(context);
            },
            child: const Text('Set Destination'),
          ),
        ],
      ),
    );
  }

  Widget _buildRideOption(
    String title,
    String price,
    String time,
    IconData icon,
    Color color,
  ) {
    return Container(
      width: 120,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(price, style: TextStyle(color: Colors.grey[600], fontSize: 10)),
          const SizedBox(height: 2),
          Text(time, style: TextStyle(color: Colors.grey[500], fontSize: 10)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final center =
        myPos ?? const LatLng(-6.7924, 39.2083); // Dar es Salaam default
    return Scaffold(
      body: Stack(
        children: [
          // Map with enhanced Bolt-like styling
          FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: 15,
              minZoom: 3,
              maxZoom: 18,
              onTap: (tapPosition, point) {
                // Set destination by tapping on map
                setState(() {
                  destination = point;
                  _destinationController.text =
                      '${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}';
                });
                _getFareEstimate();
              },
              onPositionChanged: (position, hasGesture) {
                // Auto-update nearby drivers when map moves significantly
                if (hasGesture && myPos != null) {
                  _fetchNearby();
                }
              },
            ),
            children: [
              // OpenStreetMap tiles with better styling
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'ride1',
                tileProvider: NetworkTileProvider(),
              ),

              // Current location marker with pulse animation
              if (myPos != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: myPos!,
                      width: 60,
                      height: 60,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.withValues(alpha: 0.3),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.blue,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.my_location,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

              // Destination marker with drop shadow
              if (destination != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: destination!,
                      width: 50,
                      height: 50,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.red.withValues(alpha: 0.4),
                              blurRadius: 10,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

              // Nearby drivers with car icons and availability status
              MarkerLayer(
                markers: nearby
                    .map(
                      (d) => Marker(
                        point: LatLng(
                          (d['lat'] as num).toDouble(),
                          (d['lng'] as num).toDouble(),
                        ),
                        width: 45,
                        height: 45,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.green.withValues(alpha: 0.3),
                                blurRadius: 6,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: d['status'] == 'available'
                                  ? Colors.green
                                  : Colors.orange,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.local_taxi,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),

              // Route line if destination is set (placeholder for future routing)
              if (myPos != null && destination != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: [myPos!, destination!],
                      color: Colors.blue,
                      strokeWidth: 4.0,
                      borderColor: Colors.white,
                      borderStrokeWidth: 2.0,
                    ),
                  ],
                ),
            ],
          ),

          // Top Bar with enhanced Bolt-like design
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.only(
                top: 40,
                bottom: 16,
                left: 16,
                right: 16,
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.grey[100],
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: _destinationController,
                        readOnly: true,
                        onTap: _selectDestination,
                        decoration: InputDecoration(
                          hintText: 'Where to?',
                          hintStyle: TextStyle(color: Colors.grey[600]),
                          prefixIcon: Icon(
                            Icons.search,
                            color: Colors.grey[600],
                          ),
                          suffixIcon: IconButton(
                            icon: const Icon(
                              Icons.my_location,
                              color: Color(0xFF6C63FF),
                            ),
                            onPressed: () {
                              if (myPos != null) {
                                mapController.move(myPos!, 16);
                              }
                            },
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Map Controls (Zoom and Location)
          Positioned(
            right: 16,
            bottom: 200,
            child: Column(
              children: [
                // Zoom In
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: () {
                      final currentZoom = mapController.camera.zoom;
                      mapController.move(
                        mapController.camera.center,
                        currentZoom + 1,
                      );
                    },
                    icon: const Icon(Icons.add),
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                // Zoom Out
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: () {
                      final currentZoom = mapController.camera.zoom;
                      mapController.move(
                        mapController.camera.center,
                        currentZoom - 1,
                      );
                    },
                    icon: const Icon(Icons.remove),
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                // Current Location
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF6C63FF),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: () {
                      if (myPos != null) {
                        mapController.move(myPos!, 16);
                      }
                    },
                    icon: const Icon(Icons.my_location, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),

          // Enhanced Bottom Panel with Bolt-like design
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Quick ride options (like Bolt)
                  if (destination == null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Choose your ride',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[800],
                            ),
                          ),
                          const SizedBox(height: 16),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildRideOption(
                                  'Standard',
                                  'Tsh 5,000-8,000',
                                  '4-6 min',
                                  Icons.local_taxi,
                                  Colors.blue,
                                ),
                                const SizedBox(width: 12),
                                _buildRideOption(
                                  'Comfort',
                                  'Tsh 8,000-12,000',
                                  '3-5 min',
                                  Icons.directions_car,
                                  Colors.green,
                                ),
                                const SizedBox(width: 12),
                                _buildRideOption(
                                  'XL',
                                  'Tsh 12,000-18,000',
                                  '5-8 min',
                                  Icons.airport_shuttle,
                                  Colors.purple,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Driver details section (shown when driver is assigned)
                  if (nearby.isNotEmpty && destination != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blue[200]!),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.local_taxi,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      nearby.isNotEmpty
                                          ? nearby[0]['name'] ?? 'Driver'
                                          : 'Driver',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    Text(
                                      nearby.isNotEmpty
                                          ? '${nearby[0]['vehicle_make']} ${nearby[0]['vehicle_model']} • ${nearby[0]['vehicle_plate']}'
                                          : 'Vehicle details',
                                      style: TextStyle(
                                        color: Colors.grey[600],
                                        fontSize: 12,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.star,
                                          size: 14,
                                          color: Colors.amber,
                                        ),
                                        Text(
                                          nearby.isNotEmpty
                                              ? '${nearby[0]['rating']?.toStringAsFixed(1) ?? '5.0'}'
                                              : '5.0',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  IconButton(
                                    onPressed: () async {
                                      if (nearby.isNotEmpty &&
                                          nearby[0]['phone'] != null) {
                                        final phone =
                                            nearby[0]['phone'] as String;
                                        final uri = Uri.parse('tel:$phone');
                                        if (await canLaunchUrl(uri)) {
                                          await launchUrl(uri);
                                        }
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.call,
                                      color: Colors.green,
                                    ),
                                    tooltip: 'Call Driver',
                                  ),
                                  Text(
                                    nearby.isNotEmpty
                                        ? '${nearby[0]['distance_m']?.toStringAsFixed(0) ?? '0'}m away'
                                        : 'Distance',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (_isLoadingFare)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    )
                  else if (fareEstimate != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green[200]!),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Estimated Fare',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tsh ${fareEstimate!['fare_total']?.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                          Text(
                            'Distance: ${fareEstimate!['distance_km']?.toStringAsFixed(1)} km • ${fareEstimate!['duration_min']?.toStringAsFixed(0)} min',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _showCancelRideDialog(),
                          icon: const Icon(Icons.cancel, color: Colors.red),
                          label: const Text(
                            'Cancel',
                            style: TextStyle(color: Colors.red),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.red),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: destination != null ? _requestRide : null,
                          icon: const Icon(Icons.local_taxi),
                          label: const Text('Request Ride'),
                          style: FilledButton.styleFrom(
                            backgroundColor: destination != null
                                ? null
                                : Colors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Bottom navigation
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildNavItem(Icons.home, 'Home', () {}),
                      _buildNavItem(Icons.history, 'History', () {
                        Navigator.pushNamed(context, AppRoutes.riderHistory);
                      }),
                      _buildNavItem(Icons.person, 'Profile', () {
                        Navigator.pushNamed(context, AppRoutes.riderProfile);
                      }),
                      _buildNavItem(Icons.share, 'Share', () => _shareApp()),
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

  void _showCancelRideDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Ride'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Please select a reason for cancellation:'),
            const SizedBox(height: 16),
            _buildCancelReason('Customer not ready'),
            _buildCancelReason('Unsafe location'),
            _buildCancelReason('Changed my mind'),
            _buildCancelReason('Driver taking too long'),
            _buildCancelReason('Other'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep Ride'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Ride cancelled successfully')),
              );
            },
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Cancel Ride'),
          ),
        ],
      ),
    );
  }

  Widget _buildCancelReason(String reason) {
    return RadioListTile<String>(
      title: Text(reason),
      value: reason,
      groupValue: null, // You can manage selected reason state here
      onChanged: (value) {
        // Handle reason selection
      },
    );
  }

  Widget _buildNavItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 24),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  void _shareApp() async {
    const String appLink =
        'https://play.google.com/store/apps/details?id=com.rideconnect.app';
    const String message =
        'Download RideConnect - Safe and reliable rides at your fingertips! $appLink';

    await Share.share(message, subject: 'Check out RideConnect!');
  }
}
