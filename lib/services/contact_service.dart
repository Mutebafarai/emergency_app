import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ContactService {
  static const String _storageKey = 'emergency_contacts';

  Future<List<Map<String, String>>> loadContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final String? contactsJson = prefs.getString(_storageKey);
    
    if (contactsJson == null) return [];

    try {
      final List<dynamic> decoded = jsonDecode(contactsJson);
      return decoded.map((item) => Map<String, String>.from(item)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> saveContact(String name, String number) async {
    final contacts = await loadContacts();
    contacts.add({'name': name, 'number': number});
    await _saveList(contacts);
  }

  Future<void> deleteContact(int index) async {
    final contacts = await loadContacts();
    if (index >= 0 && index < contacts.length) {
      contacts.removeAt(index);
      await _saveList(contacts);
    }
  }

  Future<void> _saveList(List<Map<String, String>> contacts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(contacts));
  }
}
