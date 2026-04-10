// File: lib/web/admin/web_dashboard_page.dart
// ignore_for_file: avoid_web_libraries_in_flutter, use_build_context_synchronously

import 'dart:html' as html; // Untuk force reload browser (membersihkan cache)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sipijar/web/app_colors.dart';

import 'tabs/tab_analisis.dart';
import 'tabs/tab_rekapitulasi.dart';
import 'tabs/tab_penanganan_kasus.dart';
import 'tabs/tab_manajemen.dart';
import 'components/footer_admin.dart';

class WebDashboardPage extends StatefulWidget {
  const WebDashboardPage({super.key});

  @override
  State<WebDashboardPage> createState() => _WebDashboardPageState();
}

class _WebDashboardPageState extends State<WebDashboardPage> {
  int _selectedIndex = 0;

  final GlobalKey<TabManajemenState> _manajemenKey = GlobalKey<TabManajemenState>();
  final GlobalKey<TabPenangananKasusState> _penangananKey = GlobalKey<TabPenangananKasusState>();

  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _pages = [
      const TabAnalisis(), 
      const TabRekapitulasi(), 
      TabPenangananKasus(key: _penangananKey), 
      TabManajemen(key: _manajemenKey), 
    ];

    // JALANKAN LOGIKA PENGECEKAN VERSI SETELAH FRAME PERTAMA RENDERING
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkUpdateStatus();
    });
  }

  // --- LOGIKA PUSH UPDATE & VERSION SYNC (AUDIT PERFORMA) ---
  Future<void> _checkUpdateStatus() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc('settings')
          .get();

      if (!doc.exists) return;

      // Versi terbaru dari Database
      String latestVersion = doc.data()?['app_version'] ?? "3.0.0";
      
      // Log Pembaruan Terintegrasi
      String changelog = doc.data()?['update_log'] ?? """
✅ REVISION UI/UX: Implementasi Modern Professional Table & Dashboard Layout.
✅ PERFORMANCE FIX: Optimasi Mapping Data 1000+ Siswa (O1 Complexity).
✅ DATABASE SYNC: Perbaikan Sinkronisasi Nama Kelas & Referensi Dokumen.
✅ MUTASI MASSAL: Fitur Kenaikan Kelas & Kelulusan (Alumni) Sekali Klik.
✅ BUG FIX: Proteksi Layar Merah (Null Safety) & Fleksibilitas Deteksi Gender.
✅ SECURITY UPGRADE: Enkripsi PIN Admin menggunakan Algoritma SHA-256.
""";

      final prefs = await SharedPreferences.getInstance();
      String? localVersion = prefs.getString('last_ack_version');

      // Jika versi di server lebih baru atau user belum pernah update
      if (localVersion == null || latestVersion != localVersion) {
        _showUpdateLogDialog(latestVersion, changelog, prefs);
      }
    } catch (e) {
      debugPrint("Gagal mengecek pembaruan: $e");
    }
  }

  void _showUpdateLogDialog(String version, String logs, SharedPreferences prefs) {
    showDialog(
      context: context,
      barrierDismissible: false, // User wajib klik update untuk bersihkan cache
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Column(
          children: [
            const Icon(Icons.system_update_alt_rounded, color: colorPrimary, size: 60),
            const SizedBox(height: 16),
            Text("Pembaruan SIPIJAR v$version", 
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22)),
          ],
        ),
        content: Container(
          width: 550,
          decoration: BoxDecoration(
            color: colorSurfaceContainerLow.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("APA YANG BARU?", 
                  style: TextStyle(fontWeight: FontWeight.w900, color: colorPrimary, letterSpacing: 1.5, fontSize: 11)),
                const SizedBox(height: 12),
                Text(logs, 
                  style: const TextStyle(fontSize: 13, height: 1.8, color: colorOnSurface, fontWeight: FontWeight.w500)),
                const SizedBox(height: 24),
                const Divider(),
                const Center(
                  child: Text(
                    "*Sistem akan memuat ulang browser untuk menerapkan optimasi terbaru.",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: colorOutline),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(bottom: 16, left: 24, right: 24),
            child: SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: () async {
                  // Simpan ke memori browser agar tidak muncul lagi
                  await prefs.setString('last_ack_version', version);
                  // FORCE HARD RELOAD (Membersihkan JS lama di browser user)
                  html.window.location.reload(); 
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: colorPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: const Text("SAYA MENGERTI, UPDATE SEKARANG", 
                  style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onMenuTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      body: Row(
        children: [
          // --- SIDEBAR KIRI ---
          Container(
            width: 260,
            decoration: const BoxDecoration(
              color: colorSurfaceContainerLowest,
              border: Border(right: BorderSide(color: colorOutlineVariant, width: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Row(
                    children: [
                      Container(
                        width: 40, height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: const DecorationImage(
                            image: AssetImage('assets/images/LOGO.png'),
                            fit: BoxFit.cover, 
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('SIPIJAR', style: TextStyle(fontFamily: 'Manrope', fontSize: 22, fontWeight: FontWeight.w800, color: colorPrimary, letterSpacing: -0.5)),
                          Text('KEDISIPLINAN SEKOLAH', style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: colorOutline, letterSpacing: 1.5)),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _buildMenuItem(0, Icons.dashboard_rounded, 'Ikhtisar'),
                      _buildMenuItem(1, Icons.report_problem_rounded, 'Catatan Pelanggaran'),
                      _buildMenuItem(2, Icons.psychology_rounded, 'Pusat Penanganan'),
                      _buildMenuItem(3, Icons.settings_rounded, 'Pengaturan Master'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // --- AREA KONTEN UTAMA ---
          Expanded(
            child: Column(
              children: [
                // HEADER ATAS
                Container(
                  height: 80,
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  decoration: BoxDecoration(
                    color: colorSurfaceContainerLowest.withValues(alpha: 0.8),
                    border: const Border(bottom: BorderSide(color: colorOutlineVariant, width: 0.5)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 350,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: colorSurfaceContainerLow,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.search, color: colorOutline, size: 20),
                            SizedBox(width: 8),
                            Text('Cari data siswa atau NISN...', style: TextStyle(color: colorOutline, fontSize: 13)),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.notifications_none_rounded, color: colorOnSurfaceVariant),
                            onPressed: () {},
                          ),
                          const SizedBox(width: 16),
                          Container(
                            height: 40,
                            padding: const EdgeInsets.only(left: 16),
                            decoration: const BoxDecoration(
                              border: Border(left: BorderSide(color: colorOutlineVariant, width: 0.5)),
                            ),
                            child: Row(
                              children: [
                                const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text('Administrator', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: colorOnSurface)),
                                    Text('Admin Utama', style: TextStyle(fontSize: 10, color: colorOutline)),
                                  ],
                                ),
                                const SizedBox(width: 12),
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: colorPrimaryContainer,
                                  child: const Icon(Icons.person, color: colorSurfaceContainerLowest, size: 20),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                
                // KONTEN HALAMAN (DYNAMIC)
                Expanded(
                  child: ClipRRect(
                    child: _pages[_selectedIndex],
                  ),
                ),

                const FooterAdmin(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(int index, IconData icon, String title) {
    final isSelected = _selectedIndex == index;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected ? colorPrimary.withValues(alpha: 0.05) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: isSelected ? const Border(right: BorderSide(color: colorPrimary, width: 4)) : null,
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(icon, color: isSelected ? colorPrimary : colorOutline, size: 22),
        title: Text(
          title,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected ? colorPrimary : colorOnSurfaceVariant,
            fontSize: 14,
          ),
        ),
        onTap: () => _onMenuTapped(index),
      ),
    );
  }
}