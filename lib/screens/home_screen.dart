import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/location_service.dart';
import '../services/firebase_service.dart';
import 'contacts_screen.dart';
import 'login_screen.dart';
import 'history_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  final LocationService _locationService = LocationService();
  final FirebaseService _firebaseService = FirebaseService();
  String? _activeAlertId;
  Position? _currentPosition;
  
  late AnimationController _glowController;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _glowAnimation = Tween<double>(begin: 10.0, end: 35.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );
    _initLocation();
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  Future<void> _initLocation() async {
    try {
      final pos = await _locationService.getCurrentLocation();
      if (mounted) setState(() => _currentPosition = pos);
    } catch (e) {
      debugPrint("Failed to get location: $e");
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  Future<void> _triggerAlert(IncidentType type, {bool isSilent = false, String reason = ''}) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(isSilent ? 'Processing silent alert...' : 'Sending alert...')),
    );

    try {
      final pos = _currentPosition ?? await _locationService.getCurrentLocation();

      final docId = await _firebaseService.sendEmergencyAlert(
        type: type, 
        position: pos,
        isSilent: isSilent,
        reason: reason,
        imageUrl: null, // Image feature removed
      );
      if (mounted) setState(() => _activeAlertId = docId);
    } catch (e) {
      debugPrint("Alert failed: $e");
    }
  }

  void _showReportDialog(IncidentType type) {
    final TextEditingController reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Report ${type.toString().split('.').last.toUpperCase()} Emergency', style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reasonController,
              decoration: InputDecoration(
                labelText: 'Reason (optional)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE63946), 
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: () {
              Navigator.pop(context);
              _triggerAlert(type, reason: reasonController.text);
            },
            child: const Text('Send Alert', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_activeAlertId != null) {
      return ActiveAlertScreen(
        alertId: _activeAlertId!,
        onResolved: () => setState(() => _activeAlertId = null),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('SEARN', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(icon: const Icon(Icons.history, color: Colors.white), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryScreen()))),
          IconButton(icon: const Icon(Icons.contacts, color: Colors.white), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactsScreen()))),
          IconButton(icon: const Icon(Icons.settings, color: Colors.white), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
          IconButton(icon: const Icon(Icons.logout, color: Colors.white), onPressed: _logout),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1D3557), Color(0xFF457B9D), Color(0xFFF1FAEE)],
            stops: [0.0, 0.4, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 20),
              const Text('Are you in an emergency?', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Tap SOS to report or long-press for silent alert', style: TextStyle(color: Colors.white70, fontSize: 14)),
              
              const SizedBox(height: 30),
              AnimatedBuilder(
                animation: _glowAnimation,
                builder: (context, child) {
                  return GestureDetector(
                    onTap: () => _triggerAlert(IncidentType.police),
                    onLongPress: () => _triggerAlert(IncidentType.police, isSilent: true),
                    child: Container(
                      width: 180,
                      height: 180,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE63946), Color(0xFFD62828)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFE63946).withOpacity(0.6),
                            blurRadius: _glowAnimation.value * 1.5,
                            spreadRadius: _glowAnimation.value,
                          ),
                          const BoxShadow(
                            color: Colors.black26,
                            blurRadius: 10,
                            offset: Offset(0, 10),
                          )
                        ],
                      ),
                      child: const Center(
                        child: Text('SOS', style: TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2)),
                      ),
                    ),
                  );
                },
              ),
              
              const Spacer(),
              
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Column(
                  children: [
                    _buildLargeServiceButton('Ambulance', Icons.local_hospital, const Color(0xFF2A9D8F), IncidentType.medical),
                    const SizedBox(height: 16),
                    _buildLargeServiceButton('Fire', Icons.local_fire_department, const Color(0xFFF4A261), IncidentType.fire),
                    const SizedBox(height: 16),
                    _buildLargeServiceButton('Police', Icons.local_police, const Color(0xFF1D3557), IncidentType.police),
                  ],
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLargeServiceButton(String label, IconData icon, Color color, IncidentType type) {
    return SizedBox(
      width: double.infinity,
      height: 80,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          elevation: 5,
        ),
        onPressed: () => _showReportDialog(type),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(width: 16),
            Text(
              label.toUpperCase(),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ActiveAlertScreen extends StatelessWidget {
  final String alertId;
  final VoidCallback onResolved;

  const ActiveAlertScreen({super.key, required this.alertId, required this.onResolved});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseService().listenToEmergency(alertId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        
        final data = snapshot.data!.data() as Map<String, dynamic>?;
        if (data == null) return const Scaffold(body: Center(child: Text('Alert data not found.')));

        final status = data['status'] ?? 'active';
        final isAcknowledged = status == 'acknowledged';

        if (status == 'resolved') {
          WidgetsBinding.instance.addPostFrameCallback((_) => onResolved());
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        return Scaffold(
          body: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isAcknowledged 
                  ? [const Color(0xFF2A9D8F), const Color(0xFF264653)]
                  : [const Color(0xFFE63946), const Color(0xFF1D3557)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(30),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                    child: Icon(
                      isAcknowledged ? Icons.check_circle : Icons.radar,
                      size: 100,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Text(
                    isAcknowledged ? 'Responder En Route' : 'Alert Broadcasted',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isAcknowledged ? 'Help is coming to your location.' : 'Searching for nearby responders...',
                    style: const TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.red.shade800,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: () async {
                          await FirebaseService().updateEmergencyStatus(alertId, 'resolved');
                          onResolved();
                        },
                        child: const Text('CANCEL REQUEST', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
