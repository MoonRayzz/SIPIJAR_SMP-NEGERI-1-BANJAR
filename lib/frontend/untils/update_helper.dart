// File: lib/frontend/utils/update_helper.dart
// Class khusus untuk menangani Notifikasi Update

// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_colors.dart'; // Sesuaikan path jika perlu

class UpdateHelper {
  // --- GANTI VERSI INI SETIAP RILIS BARU ---
  static const String currentVersion = "2.0.0"; 
  // ----------------------------------------

  /// Fungsi utama yang dipanggil dari Home Page
  static Future<void> checkAndShowDialog(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    
    // Ambil versi terakhir yang dilihat user
    final String? lastSeenVersion = prefs.getString('last_seen_app_version');

    // Jika belum pernah lihat, atau versi beda -> TAMPILKAN
    if (lastSeenVersion != currentVersion) {
      if (!context.mounted) return;
      
      await showDialog(
        context: context,
        barrierDismissible: false, // Wajib klik tombol
        builder: (context) => _buildUpdateDialog(context, prefs),
      );
    }
  }

  /// UI Dialog dipisahkan di sini agar rapi
  static Widget _buildUpdateDialog(BuildContext context, SharedPreferences prefs) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.rocket_launch_rounded, color: colorPrimary),
          SizedBox(width: 10),
          Text("Update Terbaru!", style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text("Versi 2.0 (Patch Perbaikan)", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey)),
          SizedBox(height: 16),
          Text("Halo! Kami telah melakukan perbaikan sistem:"),
          SizedBox(height: 10),
          _BulletPoint("Bug Fix"),
          _BulletPoint("Optimasi: Aplikasi lebih ringan."),
          _BulletPoint("Fitur: Perbaikan halaman dashboard"),
          _BulletPoint("UI: Grafik bulanan kini lebih akurat."),
          SizedBox(height: 10),
          Text("Terima kasih telah menggunakan SIPIJAR! Made with ❤️ | AM UNDIKSHA 2025", style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12)),
        ],
      ),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white),
          onPressed: () async {
            // Simpan bahwa user SUDAH melihat versi ini
            await prefs.setString('last_seen_app_version', currentVersion);
            Navigator.pop(context);
          },
          child: const Text("Mengerti, Lanjutkan"),
        ),
      ],
    );
  }
}

// Widget Bullet Point Kecil (Private di file ini saja)
class _BulletPoint extends StatelessWidget {
  final String text;
  const _BulletPoint(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("• ", style: TextStyle(fontWeight: FontWeight.bold, color: colorPrimary)),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}