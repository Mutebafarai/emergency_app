import 'package:url_launcher/url_launcher.dart';
import 'dart:io';

class SmsService {
  Future<void> sendEmergencySms(List<String> recipients, String message) async {
    if (recipients.isEmpty) return;

    // Different separator for Android (;) and iOS (&)
    String separator = Platform.isAndroid ? ';' : '&';
    String phones = recipients.join(separator);
    
    final Uri smsUri = Uri(
      scheme: 'sms',
      path: phones,
      queryParameters: <String, String>{
        'body': message,
      },
    );

    if (await canLaunchUrl(smsUri)) {
      await launchUrl(smsUri);
    } else {
      throw 'Could not launch SMS app';
    }
  }
}
