import 'package:url_launcher/url_launcher.dart';

/// Buka tautan di aplikasi luar (browser / pembaca PDF).
/// Mengembalikan false jika gagal dibuka.
Future<bool> bukaTautan(String url) async {
  try {
    return await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    return false;
  }
}
