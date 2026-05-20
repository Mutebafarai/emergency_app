import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/firebase_service.dart';
import 'login_screen.dart';
import 'settings_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final FirebaseService _firebaseService = FirebaseService();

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

  Widget _buildAnalyticsCharts(List<QueryDocumentSnapshot> alerts) {
    int policeCount = 0;
    int fireCount = 0;
    int medicalCount = 0;
    int resolvedCount = 0;
    int pendingCount = 0;

    for (var doc in alerts) {
      final data = doc.data() as Map<String, dynamic>;
      final type = data['type'] ?? 'unknown';
      final status = data['status'] ?? 'active';

      if (type == 'police') policeCount++;
      if (type == 'fire') fireCount++;
      if (type == 'medical') medicalCount++;

      if (status == 'resolved') resolvedCount++;
      else pendingCount++;
    }

    return SizedBox(
      height: 250,
      child: Row(
        children: [
          Expanded(
            child: Card(
              margin: const EdgeInsets.all(8),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  children: [
                    const Text('Alerts by Type', style: TextStyle(fontWeight: FontWeight.bold)),
                    Expanded(
                      child: BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          maxY: (policeCount + fireCount + medicalCount + 5).toDouble(),
                          titlesData: FlTitlesData(
                            show: true,
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (value, meta) {
                                  switch (value.toInt()) {
                                    case 0: return const Text('Pol');
                                    case 1: return const Text('Fire');
                                    case 2: return const Text('Med');
                                    default: return const Text('');
                                  }
                                },
                              ),
                            ),
                            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          ),
                          borderData: FlBorderData(show: false),
                          barGroups: [
                            BarChartGroupData(x: 0, barRods: [BarChartRodData(toY: policeCount.toDouble(), color: Colors.blue)]),
                            BarChartGroupData(x: 1, barRods: [BarChartRodData(toY: fireCount.toDouble(), color: Colors.orange)]),
                            BarChartGroupData(x: 2, barRods: [BarChartRodData(toY: medicalCount.toDouble(), color: Colors.green)]),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Card(
              margin: const EdgeInsets.all(8),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  children: [
                    const Text('Status', style: TextStyle(fontWeight: FontWeight.bold)),
                    Expanded(
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 20,
                          sections: [
                            PieChartSectionData(
                              color: Colors.green,
                              value: resolvedCount.toDouble(),
                              title: '$resolvedCount',
                              radius: 40,
                              titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                            PieChartSectionData(
                              color: Colors.orange,
                              value: pendingCount.toDouble(),
                              title: '$pendingCount',
                              radius: 40,
                              titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.circle, color: Colors.green, size: 12), Text(' Resolved '),
                        Icon(Icons.circle, color: Colors.orange, size: 12), Text(' Pending'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(icon: const Icon(Icons.settings), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firebaseService.listenToAllEmergencies(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text('No alerts.'));

          final alerts = snapshot.data!.docs;

          return Column(
            children: [
              _buildAnalyticsCharts(alerts),
              const Divider(),
              Expanded(
                child: ListView.builder(
                  itemCount: alerts.length,
                  itemBuilder: (context, index) {
                    final alertMap = alerts[index].data() as Map<String, dynamic>;
                    final typeStr = alertMap['type'] ?? 'unknown';
                    final status = alertMap['status'] ?? 'active';
                    final timestamp = alertMap['timestamp'] as Timestamp?;
                    final timeStr = timestamp != null 
                      ? DateFormat('MMM dd, hh:mm a').format(timestamp.toDate()) 
                      : 'Unknown Time';
                    
                    final citizenLat = alertMap['latitude'] as double?;
                    final citizenLng = alertMap['longitude'] as double?;
                    final responderLat = alertMap['responderLat'] as double?;
                    final responderLng = alertMap['responderLng'] as double?;
                    final imageUrl = alertMap['imageUrl'] as String?;
                    final citizenName = alertMap['citizenName'] ?? 'Unknown';
                    final responderName = alertMap['responderName'] ?? 'None';

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: ExpansionTile(
                        title: Text('${typeStr.toUpperCase()} - ${status.toUpperCase()}'),
                        subtitle: Text('Time: $timeStr\nCitizen: $citizenName'),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Location Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                const Divider(),
                                if (citizenLat != null && citizenLng != null)
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text('Citizen: ${citizenLat.toStringAsFixed(4)}, ${citizenLng.toStringAsFixed(4)}', overflow: TextOverflow.ellipsis),
                                      ),
                                      TextButton.icon(
                                        icon: const Icon(Icons.map, size: 16),
                                        label: const Text('Map'),
                                        onPressed: () => _openGoogleMaps(citizenLat, citizenLng),
                                      ),
                                    ],
                                  ),
                                if (responderLat != null && responderLng != null)
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text('Responder ($responderName): ${responderLat.toStringAsFixed(4)}, ${responderLng.toStringAsFixed(4)}', overflow: TextOverflow.ellipsis),
                                      ),
                                      TextButton.icon(
                                        icon: const Icon(Icons.map, size: 16),
                                        label: const Text('Map'),
                                        onPressed: () => _openGoogleMaps(responderLat, responderLng),
                                      ),
                                    ],
                                  ),
                                if (responderLat == null && status == 'acknowledged')
                                  Text('Responder ($responderName): Location not provided.'),
                                
                                if (imageUrl != null && imageUrl.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  const Text('Attached Image:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                  const Divider(),
                                  GestureDetector(
                                    onTap: () => _showImageDialog(imageUrl),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        imageUrl,
                                        height: 150,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder: (c, e, s) => const Text('Could not load image.'),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                label: const Text('Delete Record', style: TextStyle(color: Colors.red)),
                                onPressed: () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text("Confirm"),
                                      content: const Text("Are you sure you wish to delete this record?"),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("CANCEL")),
                                        TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("DELETE", style: TextStyle(color: Colors.red))),
                                      ],
                                    ),
                                  );
                                  if (confirm == true) {
                                    _firebaseService.deleteEmergency(alerts[index].id);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Record deleted")));
                                    }
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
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
