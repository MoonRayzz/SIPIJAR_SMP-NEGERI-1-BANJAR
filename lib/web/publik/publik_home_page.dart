// File: lib/web/publik/publik_home_page.dart
// VERSI RESPONSIF + FOOTER
// Penambahan: FooterAdmin ditaruh di bawah menggunakan Column & Expanded.

import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'tabs/tab_violation_data.dart';
import 'tabs/tab_regulation_list.dart';

// 1. IMPORT FOOTER (Pastikan path-nya sesuai lokasi folder components yg kamu copy)
import 'components/footer_admin.dart'; 

class PublikHomePage extends StatefulWidget {
  const PublikHomePage({super.key});

  @override
  State<PublikHomePage> createState() => _PublikHomePageState();
}

class _PublikHomePageState extends State<PublikHomePage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchKeyword = "";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _searchController.addListener(() {
      setState(() {
        _searchKeyword = _searchController.text.toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Deteksi Lebar Layar
    double screenWidth = MediaQuery.of(context).size.width;
    bool isMobile = screenWidth < 600;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: colorPrimary,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.public, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isMobile ? 'Portal SIPIJAR' : 'Portal Informasi SIPIJAR',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(isMobile ? 140 : 130),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 800),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  // SEARCH BAR
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: isMobile ? 'Cari...' : 'Cari Siswa, Pelanggaran, atau Aturan...',
                      prefixIcon: const Icon(Icons.search, color: colorPrimary),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 20),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  // TAB BAR RESPONSIF
                  TabBar(
                    controller: _tabController,
                    indicatorColor: Colors.white,
                    indicatorWeight: 4,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white70,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.bold, 
                      fontSize: isMobile ? 13 : 15 
                    ),
                    isScrollable: isMobile, 
                    tabAlignment: isMobile ? TabAlignment.start : TabAlignment.fill,
                    tabs: const [
                      Tab(icon: Icon(Icons.history_edu), text: 'Data Pelanggaran'),
                      Tab(icon: Icon(Icons.list_alt), text: 'Daftar Peraturan'),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
      
      // --- PERUBAHAN DI SINI ---
      body: Column( // 1. Bungkus dengan Column
        children: [
          
          // 2. KONTEN UTAMA (Expanded agar mengisi ruang kosong)
          Expanded(
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 800),
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    TabViolationData(searchKeyword: _searchKeyword),
                    TabRegulationList(searchKeyword: _searchKeyword),
                  ],
                ),
              ),
            ),
          ),

          // 3. FOOTER (Menempel di bawah)
          const FooterAdmin(),
        ],
      ),
    );
  }
}