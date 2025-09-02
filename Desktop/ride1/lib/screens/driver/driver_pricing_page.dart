// lib/screens/driver/driver_pricing_page.dart
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/routes.dart';

class DriverPricingPage extends StatefulWidget {
  static const route = AppRoutes.driverPricing;
  const DriverPricingPage({super.key});

  @override
  State<DriverPricingPage> createState() => _DriverPricingPageState();
}

class _DriverPricingPageState extends State<DriverPricingPage> {
  final perKmController = TextEditingController(text: '1.0');
  final perMinController = TextEditingController(text: '0.2');
  final minFareController = TextEditingController(text: '2.0');
  bool loading = false;

  Future<void> _savePricing() async {
    setState(() => loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getString('user_id') ?? 'driver_demo_1';
      final res = await http.post(
        Uri.parse('http://localhost:8000/driver/set-pricing'),
        body: {
          'driver_id': userId,
          'per_km': perKmController.text,
          'per_min': perMinController.text,
          'min_fare': minFareController.text,
        },
      );
      if (mounted) {
        if (res.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pricing saved successfully!')),
          );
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
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set Pricing')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: perKmController,
              decoration: const InputDecoration(
                labelText: 'Price per KM (TZS)',
                hintText: '1.0',
              ),
              keyboardType: TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: perMinController,
              decoration: const InputDecoration(
                labelText: 'Price per Minute (TZS)',
                hintText: '0.2',
              ),
              keyboardType: TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: minFareController,
              decoration: const InputDecoration(
                labelText: 'Minimum Fare (TZS)',
                hintText: '2.0',
              ),
              keyboardType: TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: loading ? null : _savePricing,
              child: loading
                  ? const CircularProgressIndicator()
                  : const Text('Save Pricing'),
            ),
          ],
        ),
      ),
    );
  }
}
