// lib/screens/common/ride_status_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../constants/routes.dart';

class RideStatusPage extends StatefulWidget {
  static const route = AppRoutes.rideStatus;
  const RideStatusPage({super.key});

  @override
  State<RideStatusPage> createState() => _RideStatusPageState();
}

class _RideStatusPageState extends State<RideStatusPage> {
  Map<String, dynamic>? ride;
  int? rideId;
  double? eta;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    ride = args?['ride'] as Map<String, dynamic>?;
    rideId = args?['rideId'] as int?;
    eta = (args?['eta'] as num?)?.toDouble();
    if (rideId != null && ride == null) {
      _fetchRide();
    }
  }

  Future<void> _fetchRide() async {
    final uri = Uri.parse('http://localhost:8000/ride/$rideId');
    try {
      final res = await http.get(uri);
      if (!mounted) return;
      if (res.statusCode == 200) {
        setState(() {
          ride = json.decode(res.body) as Map<String, dynamic>;
        });
      }
    } catch (_) {}
  }

  Future<void> _endRide() async {
    final uri = Uri.parse('http://localhost:8000/ride/$rideId/end');
    try {
      final res = await http.post(
        uri,
        body: {'distance_km': '2.0', 'duration_min': '10'},
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        setState(() {
          ride = json.decode(res.body) as Map<String, dynamic>;
        });
        // Navigate to payment and rating page
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.rideComplete,
          arguments: {'ride': ride},
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final d = ride?['driver'] as Map<String, dynamic>?;
    final status = ride?['status'] as String? ?? 'requested';
    return Scaffold(
      appBar: AppBar(title: const Text('Ride Status')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status: $status'),
            const SizedBox(height: 8),
            if (eta != null) Text('ETA: ${eta!.toStringAsFixed(1)} min'),
            const SizedBox(height: 12),
            if (d != null) ...[
              Text(
                'Driver: ${d['name'] ?? d['external_id']} (⭐ ${d['rating'] ?? '-'} )',
              ),
              Text(
                'Rates: ${d['per_km']} per km, ${d['per_min']} per min, min ${d['min_fare']}',
              ),
            ],
            const SizedBox(height: 12),
            if (ride?['fare_total'] != null)
              Text(
                'Fare total: ${ride!['fare_total']} (platform fee: ${ride!['platform_fee']})',
              ),
            const Spacer(),
            Row(
              children: [
                FilledButton.tonal(
                  onPressed: _fetchRide,
                  child: const Text('Refresh'),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: _endRide,
                  child: const Text('End Trip (Cash)'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
