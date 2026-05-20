import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:async';
import 'dart:io';

enum IncidentType { police, fire, medical, custom }
enum UserRole { citizen, responder, admin }

class FirebaseService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Sign in anonymously for rapid testing of the prototype
  Future<User?> signInAnonymously() async {
    try {
      final userCredential = await _auth.signInAnonymously();
      return userCredential.user;
    } catch (e) {
      debugPrint("Error signing in: $e");
      rethrow;
    }
  }
  
  // Set user role on initialization
  Future<void> setUserRole(String uid, UserRole role) async {
     await _firestore.collection('users').doc(uid).set({
       'role': role.name,
     }, SetOptions(merge: true));
  }

  // Sign Up with Email and Password
  Future<User?> signUpWithEmail(String email, String password, UserRole role, String name, {String? responderType}) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email, 
        password: password,
      );
      if (userCredential.user != null) {
        // Save profile and role to Firestore
        final userData = <String, dynamic>{
          'name': name,
          'email': email,
          'role': role.name,
          'createdAt': FieldValue.serverTimestamp(),
        };
        if (responderType != null) {
          userData['responderType'] = responderType;
        }
        await _firestore.collection('users').doc(userCredential.user!.uid).set(userData);
      }
      return userCredential.user;
    } catch (e) {
      debugPrint("Error signing up: $e");
      rethrow;
    }
  }

  // Sign In with Email and Password
  Future<User?> signInWithEmail(String email, String password) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential.user;
    } catch (e) {
      debugPrint("Error signing in: $e");
      rethrow;
    }
  }

  // Get user role from Firestore
  Future<UserRole?> getUserRole(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        final roleStr = doc.data()!['role'] as String?;
        if (roleStr == UserRole.responder.name) return UserRole.responder;
        if (roleStr == UserRole.admin.name) return UserRole.admin;
        return UserRole.citizen;
      }
    } catch (e) {
      debugPrint("Error getting user role: $e");
    }
    return null;
  }

  // Get responder type from Firestore
  Future<String?> getResponderType(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        return doc.data()!['responderType'] as String?;
      }
    } catch (e) {
      debugPrint("Error getting responder type: $e");
    }
    return null;
  }

  // Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Citizen Action: Trigger an alert and return the document ID
  Future<String> sendEmergencyAlert({
    required IncidentType type,
    required Position position,
    bool isSilent = false,
    String? reason,
    String? imageUrl,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User is not authenticated");

    // Fetch citizen name
    String citizenName = 'Unknown Citizen';
    try {
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      if (userDoc.exists) {
        citizenName = userDoc.data()?['name'] ?? 'Unknown Citizen';
      }
    } catch (e) {
      debugPrint("Failed to fetch citizen name: $e");
    }

    final docRef = await _firestore.collection('emergencies').add({
      'userId': user.uid,
      'citizenName': citizenName,
      'type': type.name,
      'latitude': position.latitude,
      'longitude': position.longitude,
      'timestamp': FieldValue.serverTimestamp(),
      'status': 'active', // active, acknowledged, resolved
      'isSilent': isSilent,
      'reason': reason ?? '',
      'imageUrl': imageUrl,
    });
    return docRef.id;
  }

  // Citizen Action: Upload an image to Firebase Storage
  Future<String?> uploadEmergencyImage(File imageFile) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      
      final fileName = '${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = FirebaseStorage.instance.ref().child('emergency_images/$fileName');
      
      final uploadTask = await storageRef.putFile(imageFile);
      return await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint("Failed to upload image: $e");
      return null;
    }
  }

  // Responder Action: Listen for active alerts
  Stream<QuerySnapshot> listenForActiveEmergencies() {
    return _firestore
        .collection('emergencies')
        .where('status', whereIn: ['active', 'acknowledged'])
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // Citizen Action: Listen to specific alert updates
  Stream<DocumentSnapshot> listenToEmergency(String docId) {
    return _firestore.collection('emergencies').doc(docId).snapshots();
  }

  // Citizen Action: Get all past and present emergencies for the citizen
  Stream<QuerySnapshot> getCitizenEmergencies() {
    final user = _auth.currentUser;
    if (user == null) throw Exception("User is not authenticated");
    return _firestore
        .collection('emergencies')
        .where('userId', isEqualTo: user.uid)
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // Citizen Action: Delete an emergency record
  Future<void> deleteEmergency(String docId) async {
    await _firestore.collection('emergencies').doc(docId).delete();
  }

  // Responder Action: Update alert status
  Future<void> updateEmergencyStatus(
    String docId, 
    String status, 
    {String? responderName, String? responderId, double? responderLat, double? responderLng}
  ) async {
    final Map<String, dynamic> updates = {'status': status};
    if (responderName != null) updates['responderName'] = responderName;
    if (responderId != null) updates['responderId'] = responderId;
    if (responderLat != null) updates['responderLat'] = responderLat;
    if (responderLng != null) updates['responderLng'] = responderLng;
    
    await _firestore.collection('emergencies').doc(docId).update(updates);
  }

  // Admin Action: Listen to all emergencies
  Stream<QuerySnapshot> listenToAllEmergencies() {
    return _firestore
        .collection('emergencies')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // Admin Action: Listen to all users
  Stream<QuerySnapshot> listenToAllUsers() {
    return _firestore
        .collection('users')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }
}
