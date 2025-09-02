// lib/screens/common/admin_config_page.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AdminConfigPage extends StatefulWidget {
  static const route = '/admin-config';
  const AdminConfigPage({super.key});

  @override
  State<AdminConfigPage> createState() => _AdminConfigPageState();
}

class _AdminConfigPageState extends State<AdminConfigPage> {
  final TextEditingController commission = TextEditingController();
  final TextEditingController minFare = TextEditingController();
  final TextEditingController maxFare = TextEditingController();
  final TextEditingController radius = TextEditingController();
  final TextEditingController gpsAcc = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uri = Uri.parse('http://localhost:8000/admin/config');
    final res = await http.get(uri);
    if (res.statusCode == 200 && mounted) {
      final data = json.decode(res.body) as Map<String, dynamic>;
      setState(() {
        commission.text = (data['commission_pct'] as num).toString();
        minFare.text = (data['min_fare'] as num).toString();
        maxFare.text = (data['max_fare'] as num).toString();
        radius.text = (data['default_radius_m'] as num).toString();
        gpsAcc.text = (data['gps_accuracy_max_m'] as num).toString();
      });
    }
  }

  Future<void> _save() async {
    final uri = Uri.parse('http://localhost:8000/admin/config/set');
    final res = await http.post(
      uri,
      body: {
        'commission_pct': commission.text,
        'min_fare': minFare.text,
        'max_fare': maxFare.text,
        'default_radius_m': radius.text,
        'gps_accuracy_max_m': gpsAcc.text,
      },
    );
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Saved: ${res.statusCode}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Config')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: commission,
              decoration: const InputDecoration(labelText: 'Commission %'),
            ),
            TextField(
              controller: minFare,
              decoration: const InputDecoration(labelText: 'Min fare'),
            ),
            TextField(
              controller: maxFare,
              decoration: const InputDecoration(labelText: 'Max fare'),
            ),
            TextField(
              controller: radius,
              decoration: const InputDecoration(
                labelText: 'Default radius (m)',
              ),
            ),
            TextField(
              controller: gpsAcc,
              decoration: const InputDecoration(
                labelText: 'GPS accuracy max (m)',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    );
  }
}
