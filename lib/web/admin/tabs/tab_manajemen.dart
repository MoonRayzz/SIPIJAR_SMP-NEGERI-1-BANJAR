// File: lib/web/admin/tabs/tab_manajemen.dart
// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart'; 
import 'dart:convert'; 
import 'package:sipijar/frontend/app_colors.dart';

// Import Halaman CRUD
import '../manajemen/manajemen_pelanggaran_page.dart';
import '../manajemen/manajemen_guru_page.dart';
import '../manajemen/manajemen_kelas_page.dart';
import '../manajemen/manajemen_siswa_page.dart';
import '../manajemen/manajemen_kenaikan_kelas_page.dart';
import '../manajemen/manajemen_peraturan_page.dart';
import '../manajemen/manajemen_ganti_pin_page.dart';

// KITA BUAT CLASS PUBLIK AGAR BISA DIAKSES GLOBAL KEY-NYA
class TabManajemen extends StatefulWidget {
  const TabManajemen({super.key});

  @override
  State<TabManajemen> createState() => TabManajemenState();
}

// HAPUS UNDERSCORE (_) AGAR BISA DIAKSES DARI DASHBOARD
class TabManajemenState extends State<TabManajemen> {
  
  // State Status Kunci
  bool _isUnlocked = false;

  // Fungsi Hash PIN
  String _hashPin(String pin) {
    final bytes = utf8.encode(pin);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // --- FUNGSI PUBLIK: UNTUK MENGUNCI KEMBALI (DIPANGGIL DARI DASHBOARD) ---
  void lock() {
    if (mounted) {
      setState(() {
        _isUnlocked = false;
      });
    }
  }

  // Fungsi Buka Kunci (Sekali saja di awal)
  Future<void> _unlockTab() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PinVerificationDialog(hashFunction: _hashPin),
    );

    if (result == true) {
      if (!mounted) return;
      setState(() {
        _isUnlocked = true; // BUKA AKSES
      });
    }
  }

  // Fungsi Navigasi Langsung (Tanpa PIN lagi)
  void _navigateTo(Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
  }

  @override
  Widget build(BuildContext context) {
    // JIKA TERKUNCI, TAMPILKAN LAYAR GEMBOK
    if (!_isUnlocked) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: Colors.grey[200],
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_outline_rounded, size: 80, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            const Text(
              "Akses Manajemen Terkunci",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              "Masukkan PIN Admin untuk mengakses menu manajemen data.",
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _unlockTab,
              icon: const Icon(Icons.lock_open, color: Colors.white),
              label: const Text("Buka Kunci Admin"),
              style: ElevatedButton.styleFrom(
                backgroundColor: colorPrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20),
                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            ),
          ],
        ),
      );
    }

    // JIKA TERBUKA, TAMPILKAN MENU GRID (NORMAL)
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Pusat Kontrol Admin",
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF333333)),
                      ),
                      SizedBox(height: 8),
                      Text(
                        "Silakan kelola data master. Sesi aktif hingga Anda pindah tab.",
                        style: TextStyle(fontSize: 16, color: Colors.green),
                      ),
                    ],
                  ),
                  // Tombol Kunci Manual (Opsional)
                  OutlinedButton.icon(
                    onPressed: lock, 
                    icon: const Icon(Icons.lock), 
                    label: const Text("Kunci"),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  )
                ],
              ),
              const SizedBox(height: 40),

              // GRID MENU (LANGSUNG NAVIGASI)
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: MediaQuery.of(context).size.width > 800 ? 4 : 2,
                crossAxisSpacing: 24,
                mainAxisSpacing: 24,
                childAspectRatio: 1.1,
                children: [
                  _buildMenuCard(
                    icon: Icons.gavel_rounded,
                    title: "Data Pelanggaran",
                    color: Colors.redAccent,
                    onTap: () => _navigateTo(const ManajemenPelanggaranPage()),
                  ),
                  _buildMenuCard(
                    icon: Icons.rule_folder_rounded,
                    title: "Data Peraturan",
                    color: Colors.orange,
                    onTap: () => _navigateTo(const ManajemenPeraturanPage()),
                  ),
                  _buildMenuCard(
                    icon: Icons.school_rounded,
                    title: "Master Siswa",
                    color: Colors.blue,
                    onTap: () => _navigateTo(const ManajemenSiswaPage()),
                  ),
                  _buildMenuCard(
                    icon: Icons.class_rounded,
                    title: "Master Kelas",
                    color: Colors.teal,
                    onTap: () => _navigateTo(const ManajemenKelasPage()),
                  ),
                  _buildMenuCard(
                    icon: Icons.supervisor_account_rounded,
                    title: "Data Guru",
                    color: Colors.purple,
                    onTap: () => _navigateTo(const ManajemenGuruPage()),
                  ),
                  _buildMenuCard(
                    icon: Icons.move_up_rounded,
                    title: "Kenaikan Kelas",
                    color: Colors.green,
                    onTap: () => _navigateTo(const ManajemenKenaikanKelasPage()),
                  ),
                  _buildMenuCard(
                    icon: Icons.lock_reset_rounded,
                    title: "Ganti PIN",
                    color: Colors.grey,
                    onTap: () => _navigateTo(const ManajemenGantiPinPage()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 4,
      shadowColor: color.withOpacity(0.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        hoverColor: color.withOpacity(0.05),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 48, color: color),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- DIALOG PIN (TIDAK BERUBAH) ---
class _PinVerificationDialog extends StatefulWidget {
  final String Function(String) hashFunction;
  const _PinVerificationDialog({required this.hashFunction});

  @override
  State<_PinVerificationDialog> createState() => _PinVerificationDialogState();
}

class _PinVerificationDialogState extends State<_PinVerificationDialog> {
  final TextEditingController _pinController = TextEditingController();
  bool _isChecking = false;
  String? _errorMsg;

  Future<void> _checkPin() async {
    setState(() { _isChecking = true; _errorMsg = null; });
    final inputPin = _pinController.text.trim();

    try {
      final doc = await FirebaseFirestore.instance.collection('app_config').doc('settings').get();
      if (!doc.exists) throw "Konfigurasi PIN belum diatur.";
      final correctHash = doc.data()?['managementPinHash'];
      if (correctHash == null) throw "PIN belum diset di server.";

      if (widget.hashFunction(inputPin) == correctHash) {
        if (mounted) Navigator.pop(context, true);
      } else {
        setState(() => _errorMsg = "PIN Salah!");
      }
    } catch (e) {
      setState(() => _errorMsg = "Error: $e");
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(children: [Icon(Icons.lock, color: colorPrimary), SizedBox(width: 10), Text("Keamanan Admin")]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text("Masukkan PIN 6 Digit untuk membuka akses."),
          const SizedBox(height: 16),
          TextField(
            controller: _pinController,
            obscureText: true,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: "••••••",
              counterText: "",
              errorText: _errorMsg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onSubmitted: (_) => _checkPin(),
            autofocus: true,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Batal")),
        ElevatedButton(
          onPressed: _isChecking ? null : _checkPin,
          style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white),
          child: _isChecking ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Buka"),
        ),
      ],
    );
  }
}