// lib/screens/driver/driver_home_page.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../constants/routes.dart';

class DriverHomePage extends StatefulWidget {
  static const route = AppRoutes.driverHome;
  const DriverHomePage({super.key});

  @override
  State<DriverHomePage> createState() => _DriverHomePageState();
}

class _DriverHomePageState extends State<DriverHomePage>
    with TickerProviderStateMixin {
  bool online = false;
  LatLng? myPos;
  double accuracy = 0;
  Timer? _timer;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  Map<String, dynamic> driverStats = {};
  Map<String, dynamic>? currentRide;
  String? selectedCancelReason;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _initGps();
    _loadDriverStats();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadDriverStats() async {
    // Mock driver stats - in real app, fetch from API
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      setState(() {
        driverStats = {
          'todayEarnings': 85000.0, // TZS
          'weekEarnings': 425000.0, // TZS
          'totalTrips': 127,
          'rating': 4.8,
          'acceptanceRate': 92,
          'status': 'verified', // verified, pending, rejected
          'vehicle': {
            'make': 'Toyota',
            'model': 'Corolla',
            'plate': 'T 123 ABC',
          },
        };
      });
    }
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
    await _sendUpdate();
  }

  Future<void> _sendUpdate() async {
    if (myPos == null) return;
    final uri = Uri.parse('http://localhost:8000/driver/update-location');
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id') ?? 'driver_demo_1';
      final res = await http.post(
        uri,
        body: {
          'driver_id': userId,
          'lat': myPos!.latitude.toString(),
          'lng': myPos!.longitude.toString(),
          'accuracy': accuracy.toString(),
          'online': online.toString(),
        },
      );
      if (!mounted) return;
      if (res.statusCode != 200) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Update error: ${res.body}')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Update error: $e')));
    }
  }

  void _startPeriodic() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) async {
      await _updatePosition();
      await _sendUpdate();
    });
  }

  Future<void> _updatePosition() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
        ),
      );
      if (!mounted) return;
      setState(() {
        myPos = LatLng(pos.latitude, pos.longitude);
        accuracy = pos.accuracy;
      });
    } catch (_) {}
  }

  void _callCustomer() async {
    if (currentRide != null && currentRide!['customer_phone'] != null) {
      final phone = currentRide!['customer_phone'] as String;
      final uri = Uri.parse('tel:$phone');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot make phone calls on this device'),
          ),
        );
      }
    }
  }

  void _navigateToCustomer() async {
    if (currentRide != null) {
      // Use Google Maps for navigation
      final lat = currentRide!['pickup_lat'] ?? myPos?.latitude ?? -6.7924;
      final lng = currentRide!['pickup_lng'] ?? myPos?.longitude ?? 39.2083;

      final uri = Uri.parse('google.navigation:q=$lat,$lng&mode=d');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        // Fallback to Google Maps app
        final mapsUri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
        );
        if (await canLaunchUrl(mapsUri)) {
          await launchUrl(mapsUri);
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No navigation app available')),
          );
        }
      }
    }
  }

  void _showCancelRideDialog() {
    selectedCancelReason = null; // Reset selection
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Ride'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Please select a reason for cancellation:'),
            const SizedBox(height: 16),
            _buildCancelReason('Customer did not show up'),
            _buildCancelReason('Unsafe location'),
            _buildCancelReason('Customer requested cancellation'),
            _buildCancelReason('Vehicle breakdown'),
            _buildCancelReason('Other'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep Ride'),
          ),
          FilledButton(
            onPressed: selectedCancelReason != null
                ? () {
                    Navigator.pop(context);
                    _cancelRide();
                  }
                : null,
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
      groupValue: selectedCancelReason,
      onChanged: (value) {
        setState(() {
          selectedCancelReason = value;
        });
      },
    );
  }

  void _cancelRide() {
    setState(() {
      currentRide = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ride cancelled successfully')),
    );
  }

  void _completeRide() {
    // In a real app, this would call the API to complete the ride
    setState(() {
      currentRide = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Ride completed successfully')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header with status
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        ScaleTransition(
                          scale: online
                              ? _pulseAnimation
                              : const AlwaysStoppedAnimation(1.0),
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: online ? Colors.green : Colors.grey,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: (online ? Colors.green : Colors.grey)
                                      .withValues(alpha: 0.3),
                                  blurRadius: 10,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: Icon(
                              online ? Icons.navigation : Icons.pause,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    online
                                        ? 'You\'re Online'
                                        : 'You\'re Offline',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: online
                                              ? Colors.green
                                              : Colors.grey[600],
                                        ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: driverStats['status'] == 'verified'
                                          ? Colors.green[100]
                                          : Colors.orange[100],
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      driverStats['status'] == 'verified'
                                          ? 'Verified'
                                          : 'Pending',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color:
                                            driverStats['status'] == 'verified'
                                            ? Colors.green[800]
                                            : Colors.orange[800],
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                online
                                    ? 'Ready to accept rides'
                                    : 'Tap to go online',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(color: Colors.grey[600]),
                              ),
                              if (driverStats['vehicle'] != null) ...[
                                Text(
                                  '${driverStats['vehicle']['make']} ${driverStats['vehicle']['model']} • ${driverStats['vehicle']['plate']}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[500],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Switch(
                          value: online,
                          onChanged: (v) async {
                            setState(() => online = v);
                            await _sendUpdate();
                            if (online) {
                              _startPeriodic();
                            } else {
                              _timer?.cancel();
                            }
                          },
                        ),
                      ],
                    ),

                    // Current Ride Status (if any)
                    if (currentRide != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue[200]!),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.directions_car,
                                  color: Colors.blue,
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Current Ride',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue,
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  onPressed: () => _callCustomer(),
                                  icon: const Icon(
                                    Icons.call,
                                    color: Colors.green,
                                  ),
                                  tooltip: 'Call Customer',
                                ),
                                IconButton(
                                  onPressed: () => _navigateToCustomer(),
                                  icon: const Icon(
                                    Icons.navigation,
                                    color: Colors.blue,
                                  ),
                                  tooltip: 'Navigate',
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Pickup: ${currentRide!['pickup_address'] ?? 'Customer location'}',
                              style: TextStyle(color: Colors.grey[700]),
                            ),
                            Text(
                              'Drop-off: ${currentRide!['dropoff_address'] ?? 'Destination'}',
                              style: TextStyle(color: Colors.grey[700]),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _showCancelRideDialog(),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: Colors.red),
                                    ),
                                    child: const Text(
                                      'Cancel Ride',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => _completeRide(),
                                    child: const Text('Complete Ride'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Stats Cards
              if (driverStats.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          'Today',
                          '\$${driverStats['todayEarnings']?.toStringAsFixed(2)}',
                          Icons.attach_money,
                          Colors.green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          'Rating',
                          '${driverStats['rating']}⭐',
                          Icons.star,
                          Colors.amber,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          'Trips',
                          '${driverStats['totalTrips']}',
                          Icons.local_taxi,
                          Colors.blue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          'Accept Rate',
                          '${driverStats['acceptanceRate']}%',
                          Icons.check_circle,
                          Colors.purple,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Action Buttons
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.1,
                    children: [
                      _buildActionCard(
                        'Active Rides',
                        Icons.directions_car,
                        Colors.orange,
                        online,
                        () => Navigator.pushNamed(
                          context,
                          AppRoutes.driverOffers,
                        ),
                      ),
                      _buildActionCard(
                        'Set Pricing',
                        Icons.monetization_on,
                        Colors.green,
                        true,
                        () => Navigator.pushNamed(
                          context,
                          AppRoutes.driverPricing,
                        ),
                      ),
                      _buildActionCard(
                        'My Profile',
                        Icons.person,
                        Colors.blue,
                        true,
                        () => Navigator.pushNamed(
                          context,
                          AppRoutes.driverProfile,
                        ),
                      ),
                      _buildActionCard(
                        'Earnings',
                        Icons.account_balance_wallet,
                        Colors.purple,
                        true,
                        () => Navigator.pushNamed(
                          context,
                          AppRoutes.driverEarnings,
                        ),
                      ),
                      _buildActionCard(
                        'Trip History',
                        Icons.history,
                        Colors.teal,
                        true,
                        () => Navigator.pushNamed(
                          context,
                          AppRoutes.driverHistory,
                        ),
                      ),
                      _buildActionCard(
                        'Vehicle Info',
                        Icons.car_repair,
                        Colors.indigo,
                        true,
                        () => Navigator.pushNamed(
                          context,
                          AppRoutes.driverVehicle,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildActionCard(
    String title,
    IconData icon,
    Color color,
    bool enabled,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        decoration: BoxDecoration(
          color: enabled ? Colors.white : Colors.grey[100],
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: enabled ? 0.05 : 0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: (enabled ? color : Colors.grey).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(icon, color: enabled ? color : Colors.grey, size: 24),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: enabled ? Colors.black87 : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
