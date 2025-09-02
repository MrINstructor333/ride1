// lib/screens/rider/rider_history_page.dart
import 'package:flutter/material.dart';
import '../../constants/routes.dart';

class RiderHistoryPage extends StatefulWidget {
  static const route = AppRoutes.riderHistory;
  const RiderHistoryPage({super.key});

  @override
  State<RiderHistoryPage> createState() => _RiderHistoryPageState();
}

class _RiderHistoryPageState extends State<RiderHistoryPage> {
  List<Map<String, dynamic>> _rideHistory = [];

  @override
  void initState() {
    super.initState();
    _loadRideHistory();
  }

  Future<void> _loadRideHistory() async {
    // Simulate loading ride history
    setState(() {
      _rideHistory = [
        {
          'id': 'R001',
          'date': '2025-01-15',
          'time': '14:30',
          'from': 'Uhuru Park',
          'to': 'Westlands',
          'fare': 25000.0,
          'status': 'completed',
          'driver': 'John Mwangi',
          'rating': 5.0,
        },
        {
          'id': 'R002',
          'date': '2025-01-14',
          'time': '09:15',
          'from': 'CBD',
          'to': 'Karen',
          'fare': 35000.0,
          'status': 'completed',
          'driver': 'Sarah Wanjiku',
          'rating': 4.5,
        },
        {
          'id': 'R003',
          'date': '2025-01-13',
          'time': '18:45',
          'from': 'Airport',
          'to': 'Koinange Street',
          'fare': 18000.0,
          'status': 'cancelled',
          'driver': 'David Kiprop',
          'rating': null,
        },
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ride History'),
        backgroundColor: const Color(0xFF6C63FF),
        foregroundColor: Colors.white,
      ),
      body: _rideHistory.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'No rides yet',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  Text(
                    'Your completed rides will appear here',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: _rideHistory.length,
              itemBuilder: (context, index) {
                final ride = _rideHistory[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: ListTile(
                    leading: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: ride['status'] == 'completed'
                            ? Colors.green
                            : Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        ride['status'] == 'completed'
                            ? Icons.check_circle
                            : Icons.cancel,
                        color: Colors.white,
                      ),
                    ),
                    title: Text('${ride['from']} → ${ride['to']}'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${ride['date']} at ${ride['time']}'),
                        Text('Driver: ${ride['driver']}'),
                        if (ride['rating'] != null)
                          Row(
                            children: [
                              const Icon(
                                Icons.star,
                                size: 14,
                                color: Colors.amber,
                              ),
                              Text('${ride['rating']}'),
                            ],
                          ),
                      ],
                    ),
                    trailing: Text(
                      'Tsh ${ride['fare'].toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    onTap: () {
                      // Show ride details
                      _showRideDetails(ride);
                    },
                  ),
                );
              },
            ),
    );
  }

  void _showRideDetails(Map<String, dynamic> ride) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ride ${ride['id']}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('From: ${ride['from']}'),
            Text('To: ${ride['to']}'),
            Text('Date: ${ride['date']} ${ride['time']}'),
            Text('Driver: ${ride['driver']}'),
            Text('Fare: Tsh ${ride['fare'].toStringAsFixed(0)}'),
            Text('Status: ${ride['status']}'),
            if (ride['rating'] != null) Text('Rating: ${ride['rating']} stars'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
