// File: lib/web/admin/tabs/tab_manajemen.dart
// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/web/app_colors.dart';

// Import Halaman CRUD
import '../manajemen/manajemen_pelanggaran_page.dart';
import '../manajemen/manajemen_guru_page.dart';
import '../manajemen/manajemen_kelas_page.dart';
import '../manajemen/manajemen_siswa_page.dart';
import '../manajemen/manajemen_kenaikan_kelas_page.dart';
import '../manajemen/manajemen_peraturan_page.dart';
import '../manajemen/manajemen_ganti_pin_page.dart';

class TabManajemen extends StatefulWidget {
  const TabManajemen({super.key});

  @override
  State<TabManajemen> createState() => TabManajemenState();
}

class TabManajemenState extends State<TabManajemen> {
  bool _isUnlocked = false;

  String _hashPin(String pin) {
    return sha256.convert(utf8.encode(pin)).toString();
  }

  void lock() {
    if (mounted) setState(() => _isUnlocked = false);
  }

  Future<void> _unlockTab() async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PinVerificationDialog(hashFunction: _hashPin),
    );
    if (result == true && mounted) setState(() => _isUnlocked = true);
  }

  void _navigateTo(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (context) => page));
  }

  @override
  Widget build(BuildContext context) {
    if (!_isUnlocked) return _buildLockScreen();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Pengaturan Master Data", style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: colorOnSurface)),
                  SizedBox(height: 4),
                  Text("Kelola entitas basis data SIPIJAR. Sesi aktif hingga Anda keluar.", style: TextStyle(fontSize: 14, color: colorOnSurfaceVariant)),
                ],
              ),
              OutlinedButton.icon(
                onPressed: lock, 
                icon: const Icon(Icons.lock_outline, size: 18), 
                label: const Text("Kunci Sesi"),
                style: OutlinedButton.styleFrom(foregroundColor: colorError, side: const BorderSide(color: colorError, width: 1.5), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16)),
              )
            ],
          ),
          const SizedBox(height: 40),

          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: MediaQuery.of(context).size.width > 1200 ? 4 : (MediaQuery.of(context).size.width > 800 ? 3 : 2),
            crossAxisSpacing: 24,
            mainAxisSpacing: 24,
            childAspectRatio: 1.3,
            children: [
              _buildMenuCard(icon: Icons.assignment_late_rounded, title: "Laporan Pelanggaran", desc: "Edit atau hapus rekaman fisik.", color: Colors.redAccent, onTap: () => _navigateTo(const ManajemenPelanggaranPage())),
              _buildMenuCard(icon: Icons.rule_folder_rounded, title: "Buku Peraturan", desc: "Kelola poin dan jenis sanksi.", color: Colors.orange, onTap: () => _navigateTo(const ManajemenPeraturanPage())),
              _buildMenuCard(icon: Icons.groups_rounded, title: "Database Siswa", desc: "Tambah, edit, atau hapus siswa.", color: colorPrimary, onTap: () => _navigateTo(const ManajemenSiswaPage())),
              _buildMenuCard(icon: Icons.class_rounded, title: "Database Kelas", desc: "Struktur kelas & wali kelas.", color: Colors.teal, onTap: () => _navigateTo(const ManajemenKelasPage())),
              _buildMenuCard(icon: Icons.supervisor_account_rounded, title: "Database Guru", desc: "Data tenaga pendidik.", color: Colors.purple, onTap: () => _navigateTo(const ManajemenGuruPage())),
              _buildMenuCard(icon: Icons.move_up_rounded, title: "Mutasi & Kenaikan", desc: "Pindahkan siswa antar kelas.", color: Colors.green, onTap: () => _navigateTo(const ManajemenKenaikanKelasPage())),
              _buildMenuCard(icon: Icons.admin_panel_settings_rounded, title: "Keamanan Sistem", desc: "Perbarui PIN manajemen.", color: colorSecondary, onTap: () => _navigateTo(const ManajemenGantiPinPage())),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard({required IconData icon, required String title, required String desc, required Color color, required VoidCallback onTap}) {
    return Container(
      decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withOpacity(0.3)), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))]),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: color.withOpacity(0.05),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, size: 28, color: color)),
              const Spacer(),
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: colorOnSurface)),
              const SizedBox(height: 4),
              Text(desc, style: const TextStyle(fontSize: 12, color: colorOutline)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLockScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(padding: const EdgeInsets.all(30), decoration: BoxDecoration(color: colorSurfaceContainerLow, shape: BoxShape.circle), child: const Icon(Icons.settings_suggest_rounded, size: 80, color: colorOutline)),
          const SizedBox(height: 24),
          const Text("Akses Manajemen Terkunci", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: colorOnSurface)),
          const SizedBox(height: 8),
          const Text("Masukkan PIN Administrator untuk mengubah konfigurasi database.", style: TextStyle(fontSize: 14, color: colorOnSurfaceVariant)),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: _unlockTab,
            icon: const Icon(Icons.lock_open, color: Colors.white),
            label: const Text("Buka Kunci"),
            style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
          ),
        ],
      ),
    );
  }
}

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
    try {
      final doc = await FirebaseFirestore.instance.collection('app_config').doc('settings').get();
      final correctHash = doc.data()?['managementPinHash'];
      if (correctHash == null) throw "PIN belum diset.";
      if (widget.hashFunction(_pinController.text.trim()) == correctHash) {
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
      title: const Row(children: [Icon(Icons.shield, color: colorPrimary), SizedBox(width: 10), Text("Otorisasi Database")]),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text("Kredensial diperlukan untuk akses master data."),
          const SizedBox(height: 16),
          TextField(
            controller: _pinController,
            obscureText: true,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
            keyboardType: TextInputType.number,
            decoration: InputDecoration(hintText: "••••••", counterText: "", errorText: _errorMsg, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            onSubmitted: (_) => _checkPin(),
            autofocus: true,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Batal")),
        ElevatedButton(onPressed: _isChecking ? null : _checkPin, style: ElevatedButton.styleFrom(backgroundColor: colorPrimary, foregroundColor: Colors.white), child: _isChecking ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text("Konfirmasi")),
      ],
    );
  }
}