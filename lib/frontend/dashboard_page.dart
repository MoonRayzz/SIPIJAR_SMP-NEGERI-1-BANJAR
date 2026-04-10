// File: lib/frontend/dashboard_page.dart
// VERSI 10.0 (CHART MINGGUAN DALAM PERIODE BULANAN)
// 1. Data diambil: 1 Bulan Penuh (Misal: 1 Feb - 29 Feb).
// 2. Chart: Dikelompokkan per Minggu (M1, M2, M3, M4, M5).
// 3. Top List: Akumulasi total bulan ini.
// 4. Cache & Auto Reset tetap aktif.

// ignore_for_file: avoid_print, use_build_context_synchronously

import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sipijar/frontend/contens/violation_chart.dart';
import 'app_colors.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _isLoading = true;

  // Data Dashboard
  int _violationsThisMonth = 0;
  List<FlSpot> _chartSpots = [];
  List<String> _chartBottomTitles = [];
  double _chartMaxY = 10;
  
  // Top Data
  Map<String, int> _topStudents = {};
  Map<String, int> _topClasses = {};
  Map<String, int> _topViolations = {};

  @override
  void initState() {
    super.initState();
    _initDashboardStrategy();
  }

  Future<void> _initDashboardStrategy() async {
    bool loaded = await _loadFromCache();
    if (loaded && mounted) {
      setState(() => _isLoading = false);
    }
    await _fetchMonthlyDataFromServer();
  }

  String _getCurrentMonthId() {
    final now = DateTime.now();
    return "${now.year}-${now.month}";
  }

  // --- LOAD CACHE ---
  Future<bool> _loadFromCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? cachedMonthId = prefs.getString('dashboard_month_id');
      final String currentMonthId = _getCurrentMonthId();

      if (cachedMonthId != currentMonthId) {
        await prefs.clear(); // Reset jika ganti bulan
        return false;
      }

      final String? dataString = prefs.getString('dashboard_json');
      if (dataString == null) return false;

      final Map<String, dynamic> data = jsonDecode(dataString);

      if (mounted) {
        setState(() {
          _violationsThisMonth = data['total'] ?? 0;
          _chartMaxY = (data['maxY'] as num).toDouble();
          
          List<dynamic> spots = data['chart_spots'] ?? [];
          _chartSpots = spots.map((e) => FlSpot(e['x'], e['y'])).toList();
          _chartBottomTitles = List<String>.from(data['chart_titles'] ?? []);

          _topStudents = Map<String, int>.from(data['topStudents'] ?? {});
          _topClasses = Map<String, int>.from(data['topClasses'] ?? {});
          _topViolations = Map<String, int>.from(data['topViolations'] ?? {});
        });
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  // --- SAVE CACHE ---
  Future<void> _saveToCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      List<Map<String, double>> spotsMap = _chartSpots.map((e) => {'x': e.x, 'y': e.y}).toList();

      final Map<String, dynamic> cacheData = {
        'total': _violationsThisMonth,
        'maxY': _chartMaxY,
        'chart_spots': spotsMap,
        'chart_titles': _chartBottomTitles,
        'topStudents': _topStudents,
        'topClasses': _topClasses,
        'topViolations': _topViolations,
      };

      await prefs.setString('dashboard_month_id', _getCurrentMonthId());
      await prefs.setString('dashboard_json', jsonEncode(cacheData));
    } catch (_) {}
  }

  // --- LOGIKA UTAMA: FETCH DATA BULANAN & GROUPING MINGGUAN ---
  Future<void> _fetchMonthlyDataFromServer() async {
    if (_violationsThisMonth == 0 && mounted) setState(() => _isLoading = true);

    try {
      final now = DateTime.now();
      final DateTime startOfMonth = DateTime(now.year, now.month, 1);
      final DateTime nextMonth = DateTime(now.year, now.month + 1, 1);

      // 1. Ambil Data Bulan Ini
      final monthlySnap = await FirebaseFirestore.instance
          .collection('violation_reports')
          .where('violationDate', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
          .where('violationDate', isLessThan: Timestamp.fromDate(nextMonth))
          .orderBy('violationDate', descending: false)
          .get();

      // Variabel Agregasi
      Map<String, int> studentPoints = {}; 
      Map<String, int> classCounts = {};   
      Map<String, int> violationCounts = {}; 
      
      // CHART MINGGUAN (Minggu 1, 2, 3, 4, 5)
      // Index 0 = Minggu 1 (Tgl 1-7)
      // Index 1 = Minggu 2 (Tgl 8-14) ... dst
      Map<int, double> weeklyChart = {0:0, 1:0, 2:0, 3:0, 4:0}; 
      int totalCount = 0;
      double maxY = 0;

      for (var doc in monthlySnap.docs) {
        final data = doc.data();
        totalCount++;

        // A. Chart Grouping (Per Minggu)
        final date = (data['violationDate'] as Timestamp).toDate().toLocal();
        int dayOfMonth = date.day;
        
        // Rumus: (Tanggal - 1) / 7
        // Tgl 1-7 -> Index 0 (M1)
        // Tgl 8-14 -> Index 1 (M2)
        int weekIndex = ((dayOfMonth - 1) / 7).floor();
        if (weekIndex > 4) weekIndex = 4; // Penjagaan (maksimal M5)

        weeklyChart[weekIndex] = (weeklyChart[weekIndex] ?? 0) + 1;
        if (weeklyChart[weekIndex]! > maxY) maxY = weeklyChart[weekIndex]!;

        // B. Top List (Akumulasi Bulan Ini)
        final studentName = data['studentName'] as String? ?? 'Siswa';
        final points = (data['violationPoints'] as num?)?.toInt() ?? 0;
        studentPoints[studentName] = (studentPoints[studentName] ?? 0) + points;

        final className = data['className'] as String? ?? 'Lainnya';
        classCounts[className] = (classCounts[className] ?? 0) + 1;

        final desc = data['violationDescription'] as String?;
        if (desc != null) {
          violationCounts[desc] = (violationCounts[desc] ?? 0) + 1;
        }
      }

      // --- FINALISASI DATA ---
      
      // 1. Chart Spots (M1 - M5)
      List<FlSpot> spots = [];
      List<String> titles = ['M1', 'M2', 'M3', 'M4', 'M5']; // Label Sumbu X
      
      for (int i = 0; i < 5; i++) {
        spots.add(FlSpot(i.toDouble(), weeklyChart[i]!));
      }

      // 2. Sorting Top Lists
      var sortedStudents = studentPoints.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      var sortedClasses = classCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      var sortedViolations = violationCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

      if (mounted) {
        setState(() {
          _violationsThisMonth = totalCount;
          _chartSpots = spots;
          _chartBottomTitles = titles;
          _chartMaxY = (maxY == 0) ? 5 : maxY + 2;
          
          _topStudents = Map.fromEntries(sortedStudents.take(3));
          _topClasses = Map.fromEntries(sortedClasses.take(3));
          _topViolations = Map.fromEntries(sortedViolations.take(5));
          
          _isLoading = false;
        });

        _saveToCache();
      }

    } catch (e) {
      print("Error Fetch Server: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: colorBackground,
      appBar: AppBar(
        title: const Text('Dashboard',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: colorPrimary,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _fetchMonthlyDataFromServer, 
              tooltip: 'Segarkan Data')
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _fetchMonthlyDataFromServer,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- CHART SECTION ---
                    Center(
                      child: Column(
                        children: [
                          const Text('Grafik Mingguan',
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF333333))),
                          Text('(${DateFormat('MMMM yyyy', 'id_ID').format(DateTime.now())})', // Bulan Ini
                              style:
                                  const TextStyle(fontSize: 14, color: Colors.black54)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Chart akan menampilkan M1, M2, M3, M4, M5
                    ViolationChart(
                        spots: _chartSpots,
                        bottomTitles: _chartBottomTitles,
                        maxY: _chartMaxY),
                    
                    const SizedBox(height: 24),
                    
                    // --- INFO TOTAL ---
                    _buildSectionTitle('Total Pelanggaran Bulan Ini'),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Center(
                          child: Text(
                            '$_violationsThisMonth Pelanggaran Tercatat',
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: colorError),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // --- TOP SISWA ---
                    _buildSectionTitle('Siswa Poin Tertinggi (Bulan Ini)'),
                    _topStudents.isEmpty
                        ? const Card(
                            child: ListTile(title: Text("Belum ada data bulan ini.")))
                        : Column(
                            children: _topStudents.entries
                                .map((e) => _buildAnalysisTile(
                                    icon: Icons.person,
                                    title: e.key,
                                    value: '${e.value} Poin'))
                                .toList()),
                    const SizedBox(height: 24),

                    // --- TOP KELAS ---
                    _buildSectionTitle('Kelas Rawan Pelanggaran (Bulan Ini)'),
                    _topClasses.isEmpty
                        ? const Card(
                            child: ListTile(title: Text("Belum ada data bulan ini.")))
                        : Column(
                            children: _topClasses.entries
                                .map((e) => _buildAnalysisTile(
                                    icon: Icons.class_,
                                    title: e.key,
                                    value: '${e.value} Kasus'))
                                .toList()),
                    
                    const SizedBox(height: 24),

                    // --- TOP VIOLATIONS ---
                    _buildSectionTitle('Pelanggaran Terbanyak (Top 5)'),
                    _topViolations.isEmpty
                        ? const Card(
                            child: ListTile(title: Text("Belum ada data bulan ini.")))
                        : Column(
                            children: _topViolations.entries
                                .map((e) => _buildAnalysisTile(
                                    icon: Icons.gavel_rounded, 
                                    title: e.key,
                                    value: '${e.value} Kasus'))
                                .toList()),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title,
        style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF333333)));
  }

  Widget _buildAnalysisTile(
      {required IconData icon, required String title, required String value}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: colorPrimary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        trailing: Text(value,
            style: const TextStyle(
                fontWeight: FontWeight.bold, color: Colors.black54)),
      ),
    );
  }
}