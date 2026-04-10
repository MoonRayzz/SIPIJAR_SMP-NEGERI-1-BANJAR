// File: lib/web/admin/web_dashboard_page.dart
// VERSI 4.1 (DENGAN FOOTER GLOBAL)
// Menambahkan FooterAdmin di bawah TabBarView agar muncul di semua tab.

// ignore_for_file: avoid_print

import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

// Import Halaman Tab
import 'tabs/tab_rekapitulasi.dart';
import 'tabs/tab_analisis.dart';
import 'tabs/tab_manajemen.dart';
import 'tabs/tab_penanganan_kasus.dart';

// 1. IMPORT FOOTER YANG SUDAH DIBUAT TADI
import 'components/footer_admin.dart'; 

class WebDashboardPage extends StatefulWidget {
  const WebDashboardPage({super.key});

  @override
  State<WebDashboardPage> createState() => _WebDashboardPageState();
}

class _WebDashboardPageState extends State<WebDashboardPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final GlobalKey<TabManajemenState> _manajemenKey =
      GlobalKey<TabManajemenState>();
  final GlobalKey<TabPenangananKasusState> _penangananKey =
      GlobalKey<TabPenangananKasusState>();

  final int _actionNeededCount = 0; 

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      setState(() {}); 
    });
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA), // Background abu muda agar footer terlihat
      appBar: AppBar(
        backgroundColor: colorPrimary,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.admin_panel_settings, color: Colors.white, size: 28),
            const SizedBox(width: 12),
            const Text(
              'SIPIJAR ADMIN',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2),
            ),
            const Spacer(),
            if (_actionNeededCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: colorError,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "$_actionNeededCount Perlu Tindakan",
                  style: const TextStyle(
                      color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 4,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          tabs: const [
            Tab(icon: Icon(Icons.table_chart), text: 'Rekapitulasi'),
            Tab(icon: Icon(Icons.pie_chart), text: 'Analisis'),
            Tab(icon: Icon(Icons.warning_rounded), text: 'Penanganan'),
            Tab(icon: Icon(Icons.manage_accounts), text: 'Manajemen'),
          ],
        ),
      ),
      
      // --- MODIFIKASI DI SINI ---
      body: Column( // 1. Bungkus dengan Column
        children: [
          
          // 2. TabBarView dibungkus Expanded agar mengisi ruang kosong
          Expanded(
            child: TabBarView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(), 
              children: [
                const TabRekapitulasi(),
                const TabAnalisis(),
                TabPenangananKasus(key: _penangananKey),
                TabManajemen(key: _manajemenKey),
              ],
            ),
          ),

          // 3. Footer ditaruh paling bawah (Sticky Footer)
          const FooterAdmin(),
        ],
      ),
    );
  }
}