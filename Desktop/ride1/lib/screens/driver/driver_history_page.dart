// lib/screens/driver/driver_history_page.dart
import 'package:flutter/material.dart';
import '../../constants/routes.dart';

class DriverHistoryPage extends StatefulWidget {
  static const route = AppRoutes.driverHistory;
  const DriverHistoryPage({super.key});

  @override
  State<DriverHistoryPage> createState() => _DriverHistoryPageState();
}

class _DriverHistoryPageState extends State<DriverHistoryPage> {
  List<Map<String, dynamic>> tripHistory = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTripHistory();
  }

  Future<void> _loadTripHistory() async {
    setState(() => _isLoading = true);
    await Future.delayed(const Duration(seconds: 1));

    if (mounted) {
      setState(() {
        tripHistory = [
          {
            'id': 'TRP001',
            'date': '2025-08-25',
            'time': '14:30',
            'pickup': 'Kivukoni Front',
            'destination': 'University of Dar es Salaam',
            'distance': '12.5 km',
            'duration': '25 min',
            'fare': 15.50,
            'status': 'completed',
            'rating': 5,
            'paymentMethod': 'Cash',
          },
          {
            'id': 'TRP002',
            'date': '2025-08-25',
            'time': '11:15',
            'pickup': 'Mlimani City',
            'destination': 'Sinza',
            'distance': '8.2 km',
            'duration': '18 min',
            'fare': 12.00,
            'status': 'completed',
            'rating': 4,
            'paymentMethod': 'M-Pesa',
          },
          {
            'id': 'TRP003',
            'date': '2025-08-24',
            'time': '16:45',
            'pickup': 'Posta',
            'destination': 'Mbezi Beach',
            'distance': '15.8 km',
            'duration': '32 min',
            'fare': 22.75,
            'status': 'completed',
            'rating': 5,
            'paymentMethod': 'Cash',
          },
          {
            'id': 'TRP004',
            'date': '2025-08-24',
            'time': '09:20',
            'pickup': 'Kariakoo',
            'destination': 'Mwenge',
            'distance': '7.3 km',
            'duration': '20 min',
            'fare': 10.50,
            'status': 'cancelled',
            'rating': null,
            'paymentMethod': null,
          },
        ];
        _isLoading = false;
      });
    }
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
              Colors.blue.withValues(alpha: 0.1),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(20.0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    const Expanded(
                      child: Text(
                        'Trip History',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),

              // Stats Summary
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(20),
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
                child: Row(
                  children: [
                    Expanded(
                      child: _buildStatItem(
                        'Total Trips',
                        '${tripHistory.length}',
                        Icons.local_taxi,
                      ),
                    ),
                    Container(width: 1, height: 40, color: Colors.grey[300]),
                    Expanded(
                      child: _buildStatItem(
                        'Completed',
                        '${tripHistory.where((t) => t['status'] == 'completed').length}',
                        Icons.check_circle,
                      ),
                    ),
                    Container(width: 1, height: 40, color: Colors.grey[300]),
                    Expanded(
                      child: _buildStatItem('Avg Rating', '4.7⭐', Icons.star),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Trip List
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : tripHistory.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.history, size: 64, color: Colors.grey),
                            SizedBox(height: 16),
                            Text('No trip history yet'),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: tripHistory.length,
                        itemBuilder: (context, index) {
                          final trip = tripHistory[index];
                          return _buildTripCard(trip);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String title, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 24, color: Colors.blue),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  Widget _buildTripCard(Map<String, dynamic> trip) {
    final isCompleted = trip['status'] == 'completed';
    final statusColor = isCompleted ? Colors.green : Colors.red;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                trip['id'],
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  trip['status'].toString().toUpperCase(),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Icon(Icons.radio_button_checked, color: Colors.green, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  trip['pickup'],
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.location_on, color: Colors.red, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  trip['destination'],
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${trip['date']} ${trip['time']}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  Text(
                    '${trip['distance']} • ${trip['duration']}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
              if (isCompleted) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '\$${trip['fare'].toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    if (trip['rating'] != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${trip['rating']}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          const Icon(Icons.star, size: 12, color: Colors.amber),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
