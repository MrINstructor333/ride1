import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

// Import organized screens
import 'screens/auth/welcome_page.dart';
import 'screens/auth/login_page.dart';
import 'screens/auth/role_select_page.dart';
import 'screens/auth/client_registration_page.dart';
import 'screens/auth/driver_registration_page.dart';
import 'screens/rider/rider_home_page.dart';
import 'screens/rider/rider_history_page.dart';
import 'screens/rider/rider_profile_page.dart';
import 'screens/driver/driver_home_page.dart';
import 'screens/driver/driver_pricing_page.dart';
import 'screens/driver/driver_offers_page.dart';
import 'screens/driver/driver_profile_page.dart';
import 'screens/driver/driver_earnings_page.dart';
import 'screens/driver/driver_history_page.dart';
import 'screens/driver/driver_vehicle_page.dart';
import 'screens/common/ride_status_page.dart';
import 'screens/common/ride_complete_page.dart';
import 'screens/common/dev_counter_page.dart';
import 'screens/common/admin_config_page.dart';

// Import constants and services
import 'constants/routes.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RideConnect',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C63FF),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 8,
            shadowColor: Colors.black26,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          ),
        ),
        cardTheme: const CardThemeData(
          elevation: 8,
          shadowColor: Colors.black12,
        ),
      ),
      home: const WelcomePage(),
      routes: {
        AppRoutes.welcome: (_) => const WelcomePage(),
        AppRoutes.login: (_) => const LoginPage(),
        AppRoutes.roleSelect: (_) => const RoleSelectPage(),
        AppRoutes.clientRegistration: (_) => const ClientRegistrationPage(),
        AppRoutes.driverRegistration: (_) => const DriverRegistrationPage(),
        AppRoutes.riderHome: (_) => const RiderHomePage(),
        AppRoutes.riderHistory: (_) => const RiderHistoryPage(),
        AppRoutes.riderProfile: (_) => const RiderProfilePage(),
        AppRoutes.driverHome: (_) => const DriverHomePage(),
        AppRoutes.driverPricing: (_) => const DriverPricingPage(),
        AppRoutes.driverOffers: (_) => const DriverOffersPage(),
        AppRoutes.driverProfile: (_) => const DriverProfilePage(),
        AppRoutes.driverEarnings: (_) => const DriverEarningsPage(),
        AppRoutes.driverHistory: (_) => const DriverHistoryPage(),
        AppRoutes.driverVehicle: (_) => const DriverVehiclePage(),
        AppRoutes.devCounter: (_) => const DevCounterPage(),
        AppRoutes.rideStatus: (_) => const RideStatusPage(),
        AppRoutes.rideComplete: (_) => const RideCompletePage(),
        AppRoutes.adminConfig: (_) => const AdminConfigPage(),
      },
    );
  }
}

class AuthCheckPage extends StatefulWidget {
  const AuthCheckPage({super.key});

  @override
  State<AuthCheckPage> createState() => _AuthCheckPageState();
}

class _AuthCheckPageState extends State<AuthCheckPage> {
  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    await Future.delayed(const Duration(milliseconds: 100)); // Allow build
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (!mounted) return;

    if (token != null) {
      Navigator.pushReplacementNamed(context, RoleSelectPage.route);
    } else {
      Navigator.pushReplacementNamed(context, WelcomePage.route);
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

// === SCREENS MOVED TO ORGANIZED FOLDERS ===
// All screen classes have been moved to their respective folders:
// - Auth screens: lib/screens/auth/
// - Rider screens: lib/screens/rider/
// - Driver screens: lib/screens/driver/
// - Common screens: lib/screens/common/
