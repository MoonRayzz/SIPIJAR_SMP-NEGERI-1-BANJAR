// File: lib/frontend/dashboard_page.dart
// VERSI 2.1 (FITUR ANALISIS TOP PELANGGARAN)
// 1. (V2.0) Optimasi 'Top Siswa' sudah diterapkan.
// 2. (V2.1) Menambahkan state baru: `_topViolations`.
// 3. (V2.1) Di `_loadDashboardData`, 'menumpang' pada kueri `allReportsSnapshot.get()`
//    (yang masih dipakai untuk 'Top Kelas') untuk menambahkan logika
//    agregasi (perhitungan) 'Top 5 Pelanggaran'.
// 4. (V2.1) Menambahkan widget baru di `build()` untuk menampilkan
//    hasil `_topViolations`.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/frontend/contens/violation_chart.dart';
import 'app_colors.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _isLoading = true;

  List<FlSpot> _chartSpots = [];
  List<String> _chartBottomTitles = [];
  double _chartMaxY = 30;
  int _violationsThisMonth = 0;
  Map<String, int> _topStudents = {};
  Map<String, int> _topClasses = {};
  Map<String, int> _topViolations = {}; // <-- 1. STATE BARU

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);

    try {
      // 1. AMBIL TOP SISWA (KUERI BARU YANG SANGAT RINGAN)
      final topStudentsSnap = await FirebaseFirestore.instance
          .collection('students')
          .orderBy('totalViolationPoints', descending: true)
          .limit(3)
          .get();

      Map<String, int> topStudentsData = {};
      for (var doc in topStudentsSnap.docs) {
        final data = doc.data();
        final points = (data['totalViolationPoints'] as num?)?.toInt() ?? 0;
        if (points > 0) {
          topStudentsData[data['studentName'] ?? 'Nama?'] = points;
        }
      }
      if (mounted) {
        setState(() {
          _topStudents = topStudentsData;
        });
      }

      // 2. AMBIL DATA CHART (6 BULAN) - (Tidak Berubah)
      final now = DateTime.now();
      final sixMonthsAgo = DateTime(now.year, now.month - 5, 1);
      var chartSnapshot = await FirebaseFirestore.instance
          .collection('violation_reports')
          .where('violationDate', isGreaterThanOrEqualTo: sixMonthsAgo)
          .get();

      if (!mounted) return;

      Map<String, double> monthlyCounts = {};
      List<String> monthLabels = [];
      double maxCount = 0;

      for (int i = 5; i >= 0; i--) {
        final month = DateTime(now.year, now.month - i, 1);
        final monthKey = DateFormat('yyyy-MM').format(month);
        monthlyCounts[monthKey] = 0;
        monthLabels.add(DateFormat('MMM').format(month));
      }

      if (chartSnapshot.docs.isNotEmpty) {
        for (var doc in chartSnapshot.docs) {
          final date = (doc['violationDate'] as Timestamp).toDate();
          final monthKey = DateFormat('yyyy-MM').format(date);
          if (monthlyCounts.containsKey(monthKey)) {
            monthlyCounts[monthKey] = monthlyCounts[monthKey]! + 1;
            if (monthlyCounts[monthKey]! > maxCount) {
              maxCount = monthlyCounts[monthKey]!;
            }
          }
        }
      }

      List<FlSpot> spots = [];
      int i = 0;
      monthlyCounts.forEach((key, value) {
        spots.add(FlSpot(i.toDouble(), value));
        i++;
      });

      // 3. AMBIL DATA TOP KELAS, TOP PELANGGARAN, & BULAN INI (Masih Berat)
      Map<String, int> classCases = {};
      Map<String, int> violationCounts = {}; // <-- 2. Variabel perhitungan BARU
      int violationsThisMonthCount = 0;
      final startOfMonth = DateTime(now.year, now.month, 1);

      // Kueri ini masih diperlukan untuk Top Kelas & Pelanggaran Bulan Ini
      var allReportsSnapshot =
          await FirebaseFirestore.instance.collection('violation_reports').get();

      for (var doc in allReportsSnapshot.docs) {
        // ignore: unnecessary_cast
        final data = doc.data() as Map<String, dynamic>;

        // Logika Top Kelas (Sudah ada)
        final className = data['className'] as String;
        classCases[className] = (classCases[className] ?? 0) + 1;

        // Logika Bulan Ini (Sudah ada)
        if ((data['violationDate'] as Timestamp).toDate().isAfter(startOfMonth)) {
          violationsThisMonthCount++;
        }

        // --- 3. LOGIKA BARU UNTUK TOP PELANGGARAN ---
        final description = data['violationDescription'] as String?;
        if (description != null) {
          violationCounts[description] =
              (violationCounts[description] ?? 0) + 1;
        }
        // --- AKHIR LOGIKA BARU ---
      }

      // Proses Top Kelas (Sudah ada)
      var sortedClasses = classCases.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      _topClasses = Map.fromEntries(sortedClasses.take(3));

      // --- 3. LOGIKA BARU UNTUK SORTING TOP PELANGGARAN ---
      var sortedViolations = violationCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      _topViolations = Map.fromEntries(sortedViolations.take(5)); // Ambil Top 5
      // --- AKHIR LOGIKA BARU ---

      // 4. SET STATE AKHIR
      if (mounted) {
        setState(() {
          _chartSpots = spots;
          _chartBottomTitles = monthLabels;
          _chartMaxY = (maxCount == 0) ? 30 : (maxCount / 5).ceil() * 5.0 + 5;
          _violationsThisMonth = violationsThisMonthCount;
          _topClasses = _topClasses;
          _topViolations = _topViolations; // <-- 4. Set state BARU
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Error loading dashboard data: $e");
      if (mounted) {
        setState(() => _isLoading = false);
        _showErrorDialog("Gagal Memuat Data", "Terjadi error: $e");
      }
    }
  }

  // Helper untuk menampilkan error
  Future<void> _showErrorDialog(String title, String message) async {
    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.error_outline_rounded, color: colorError),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18)),
            ),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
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
              onPressed: _loadDashboardData,
              tooltip: 'Segarkan Data')
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        children: const [
                          Text('Tren Pelanggaran',
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF333333))),
                          Text('(6 Bulan Terakhir)',
                              style:
                                  TextStyle(fontSize: 14, color: Colors.black54)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ViolationChart(
                        spots: _chartSpots,
                        bottomTitles: _chartBottomTitles,
                        maxY: _chartMaxY),
                    const SizedBox(height: 24),
                    _buildSectionTitle('Analisis Bulan Ini'),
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
                    _buildSectionTitle('Siswa Poin Tertinggi (Top 3)'),
                    _topStudents.isEmpty
                        ? const Card(
                            child: ListTile(title: Text("Tidak ada data.")))
                        : Column(
                            children: _topStudents.entries
                                .map((e) => _buildAnalysisTile(
                                    icon: Icons.person,
                                    title: e.key,
                                    value: '${e.value} Poin'))
                                .toList()),
                    const SizedBox(height: 24),
                    _buildSectionTitle('Kelas Rawan Pelanggaran (Top 3)'),
                    _topClasses.isEmpty
                        ? const Card(
                            child: ListTile(title: Text("Tidak ada data.")))
                        : Column(
                            children: _topClasses.entries
                                .map((e) => _buildAnalysisTile(
                                    icon: Icons.class_,
                                    title: e.key,
                                    value: '${e.value} Kasus'))
                                .toList()),
                    
                    // --- 4. BAGIAN UI BARU ---
                    const SizedBox(height: 24),
                    _buildSectionTitle('Pelanggaran Terbanyak (Top 5)'),
                    _topViolations.isEmpty
                        ? const Card(
                            child: ListTile(title: Text("Tidak ada data.")))
                        : Column(
                            children: _topViolations.entries
                                .map((e) => _buildAnalysisTile(
                                    icon: Icons.gavel_rounded, // Ikon baru
                                    title: e.key,
                                    value: '${e.value} Kasus'))
                                .toList()),
                    // --- AKHIR BAGIAN UI BARU ---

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