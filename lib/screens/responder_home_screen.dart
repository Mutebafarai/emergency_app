import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/firebase_service.dart';
import 'login_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'settings_screen.dart';

class ResponderHomeScreen extends StatefulWidget {
  const ResponderHomeScreen({super.key});

  @override
  State<ResponderHomeScreen> createState() => _ResponderHomeScreenState();
}

class _ResponderHomeScreenState extends State<ResponderHomeScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final AudioPlayer _audioPlayer = AudioPlayer();
  String? _responderType;
  bool _isLoadingType = true;
  int _previousAlertCount = 0;
  bool _isAlarmRinging = false;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _fetchResponderType();
  }

  @override
  void dispose() {
    _audioPlayer.stop();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _fetchResponderType() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final type = await _firebaseService.getResponderType(user.uid);
      if (mounted) {
        setState(() {
          _responderType = type;
          _isLoadingType = false;
        });
      }
    } else {
      if (mounted) {
        setState(() => _isLoadingType = false);
      }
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

  void _openGoogleMaps(double lat, double lng) async {
    final Uri url = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (!await launchUrl(url)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open map.')));
    }
  }

  void _playSound() async {
    if (_isMuted || _isAlarmRinging) return;
    try {
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.play(UrlSource('https://actions.google.com/sounds/v1/alarms/beep_short.ogg'));
      _isAlarmRinging = true;
    } catch (e) {
      debugPrint("Audio play error: $e");
    }
  }

  void _stopSound() async {
    if (!_isAlarmRinging) return;
    try {
      await _audioPlayer.stop();
      _isAlarmRinging = false;
    } catch (e) {
      debugPrint("Audio stop error: $e");
    }
  }

  void _showImageDialog(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: const Text('Attached Image'),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            InteractiveViewer(
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Text('Could not load image.'),
                ),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.open_in_browser),
              label: const Text('Open in Browser'),
              onPressed: () => launchUrl(Uri.parse(imageUrl)),
            )
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, int count, Color color) {
    return Expanded(
      child: Card(
        color: color.withOpacity(0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: color.withOpacity(0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            children: [
              Text(
                count.toString(),
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color),
              ),
              Text(
                title,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Responder Dashboard'),
        actions: [
          IconButton(
            icon: Icon(_isMuted ? Icons.volume_off : Icons.volume_up),
            onPressed: () {
              setState(() {
                _isMuted = !_isMuted;
                if (_isMuted) _stopSound();
              });
            },
          ),
          IconButton(icon: const Icon(Icons.settings), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: _isLoadingType
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<QuerySnapshot>(
              stream: _firebaseService.listenToAllEmergencies(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  _previousAlertCount = 0;
                  return const Center(child: Text('No emergencies found.'));
                }

                final allAlerts = snapshot.data!.docs;
                final myAlerts = _responderType == null || _responderType == 'all'
                    ? allAlerts
                    : allAlerts.where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        return data['type'] == _responderType;
                      }).toList();

                final pendingAlerts = myAlerts.where((a) {
                  final s = (a.data() as Map<String, dynamic>)['status'];
                  return s == 'active' || s == 'acknowledged';
                }).toList();
                
                final resolvedAlertsCount = myAlerts.length - pendingAlerts.length;

                final activeAlertsCount = pendingAlerts.where((a) => (a.data() as Map<String, dynamic>)['status'] == 'active').length;
                if (activeAlertsCount > _previousAlertCount) {
                  _playSound();
                } else if (activeAlertsCount == 0 && _isAlarmRinging) {
                  _stopSound();
                }
                _previousAlertCount = activeAlertsCount;

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          _buildStatCard('Pending', pendingAlerts.length, Colors.orange),
                          const SizedBox(width: 16),
                          _buildStatCard('Resolved', resolvedAlertsCount, Colors.green),
                        ],
                      ),
                    ),
                    const Divider(),
                    Expanded(
                      child: pendingAlerts.isEmpty 
                        ? const Center(child: Text('No pending emergencies.'))
                        : ListView.builder(
                        itemCount: pendingAlerts.length,
                        itemBuilder: (context, index) {
                          final alertMap = pendingAlerts[index].data() as Map<String, dynamic>;
                          final docId = pendingAlerts[index].id;
                          
                          final typeStr = alertMap['type'] ?? 'unknown';
                          final isSilent = alertMap['isSilent'] ?? false;
                          final status = alertMap['status'] ?? 'active';
                          final lat = alertMap['latitude'];
                          final lng = alertMap['longitude'];
                          final citizenName = alertMap['citizenName'] ?? 'Unknown';
                          final reason = alertMap['reason'] as String?;
                          final imageUrl = alertMap['imageUrl'] as String?;

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            elevation: 4,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            child: Padding(
                              padding: const EdgeInsets.all(12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text('${typeStr.toUpperCase()} ${isSilent ? "(SILENT)" : ""}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: isSilent ? Colors.red : Colors.black)),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const SizedBox(height: 8),
                                        Text('Status: ${status.toUpperCase()}'),
                                        Text('Citizen: $citizenName'),
                                        Text('Location: ${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}'),
                                        if (reason != null && reason.isNotEmpty) 
                                          Padding(
                                            padding: const EdgeInsets.only(top: 8.0),
                                            child: Text('Reason: $reason', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                                          ),
                                      ],
                                    ),
                                    trailing: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        if (status != 'acknowledged')
                                          ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                                            icon: const Icon(Icons.check_circle_outline, size: 16),
                                            label: const Text('Accept'),
                                            onPressed: () {
                                              final uid = FirebaseAuth.instance.currentUser?.uid;
                                              _firebaseService.updateEmergencyStatus(docId, 'acknowledged', responderId: uid, responderName: 'Unit');
                                            },
                                          )
                                        else
                                          ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                                            icon: const Icon(Icons.check, size: 16),
                                            label: const Text('Resolve'),
                                            onPressed: () => _firebaseService.updateEmergencyStatus(docId, 'resolved'),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      icon: const Icon(Icons.map),
                                      label: const Text('Open in Maps'),
                                      onPressed: () => _openGoogleMaps(lat, lng),
                                    ),
                                  ),
                                  if (imageUrl != null && imageUrl.isNotEmpty) ...[
                                    const Divider(),
                                    const Text('Attached Image:', style: TextStyle(fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 8),
                                    GestureDetector(
                                      onTap: () => _showImageDialog(imageUrl),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          imageUrl,
                                          height: 120,
                                          width: double.infinity,
                                          fit: BoxFit.cover,
                                          errorBuilder: (c, e, s) => const Text('Could not load image.'),
                                        ),
                                      ),
                                    ),
                                  ]
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
