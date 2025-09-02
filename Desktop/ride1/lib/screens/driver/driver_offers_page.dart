// lib/screens/driver/driver_offers_page.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../constants/routes.dart';

class DriverOffersPage extends StatefulWidget {
  static const route = AppRoutes.driverOffers;
  const DriverOffersPage({super.key});

  @override
  State<DriverOffersPage> createState() => _DriverOffersPageState();
}

class _DriverOffersPageState extends State<DriverOffersPage> {
  WebSocketChannel? _channel;
  List<Map<String, dynamic>> offers = [];
  StreamSubscription? _subscription;

  @override
  void initState() {
    super.initState();
    _connectWebSocket();
  }

  void _connectWebSocket() {
    try {
      _channel = WebSocketChannel.connect(
        Uri.parse('ws://localhost:8000/ws/echo'),
      );
      _subscription = _channel!.stream.listen(
        (data) {
          final message = json.decode(data);
          if (message['event'] == 'offer') {
            setState(() {
              offers.add({
                'ride_id': message['ride_id'],
                'timestamp': DateTime.now().toIso8601String(),
                'status': 'pending',
              });
            });
            _showOfferDialog(message);
          }
        },
        onError: (error) {
          debugPrint('WebSocket error: $error');
        },
      );
    } catch (e) {
      debugPrint('WebSocket connection failed: $e');
    }
  }

  void _showOfferDialog(Map<String, dynamic> message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('New Ride Request!'),
        content: Text(
          'Ride ID: ${message['ride_id']}\nWould you like to accept?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _declineOffer(message['ride_id']);
            },
            child: const Text('Decline'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _acceptOffer(message['ride_id']);
            },
            child: const Text('Accept'),
          ),
        ],
      ),
    );
  }

  Future<void> _acceptOffer(int rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id') ?? 'driver_demo_1';
      final res = await http.post(
        Uri.parse('http://localhost:8000/ride/$rideId/offer/accept'),
        body: {'driver_id': userId},
      );
      if (mounted) {
        if (res.statusCode == 200) {
          setState(() {
            final idx = offers.indexWhere((o) => o['ride_id'] == rideId);
            if (idx >= 0) offers[idx]['status'] = 'accepted';
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Offer accepted!')));
        } else {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: ${res.body}')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _declineOffer(int rideId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id') ?? 'driver_demo_1';
      final res = await http.post(
        Uri.parse('http://localhost:8000/ride/$rideId/offer/decline'),
        body: {'driver_id': userId},
      );
      if (mounted) {
        if (res.statusCode == 200) {
          setState(() {
            final idx = offers.indexWhere((o) => o['ride_id'] == rideId);
            if (idx >= 0) offers[idx]['status'] = 'declined';
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Offer declined')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _channel?.sink.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ride Offers')),
      body: offers.isEmpty
          ? const Center(child: Text('Waiting for ride requests...'))
          : ListView.builder(
              itemCount: offers.length,
              itemBuilder: (context, index) {
                final offer = offers[index];
                return Card(
                  child: ListTile(
                    title: Text('Ride ${offer['ride_id']}'),
                    subtitle: Text('Status: ${offer['status']}'),
                    trailing: Text(
                      offer['timestamp'].toString().substring(11, 16),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
