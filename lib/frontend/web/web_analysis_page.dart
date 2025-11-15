// File: lib/frontend/web/web_analysis_page.dart
// VERSI 1.2 (REFACTOR TAB)
// 1. (V1.1) Perbaikan bug SideTitleWidget.
// 2. (V1.2) MENGHAPUS AppBar. Halaman ini sekarang akan menjadi
//    child dari TabBarView di WebDashboardPage, sehingga tidak
//    memerlukan AppBar-nya sendiri.
// 3. Mengganti Scaffold dengan Container/Padding sederhana.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart'; // Pastikan path benar

class WebAnalysisPage extends StatefulWidget {
  const WebAnalysisPage({super.key});

  @override
  State<WebAnalysisPage> createState() => _WebAnalysisPageState();
}

class _WebAnalysisPageState extends State<WebAnalysisPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = true;

  // Data untuk Top 10 Pelanggaran (Pie Chart)
  Map<String, int> _topViolations = {};

  // Data untuk Jam Rawan (Bar Chart)
  // Map<Jam (0-23), Jumlah Kasus>
  Map<int, int> _hourlyCounts = {};

  // Data untuk Hari Rawan (Bar Chart)
  // Map<Hari (1=Senin s/d 7=Minggu), Jumlah Kasus>
  Map<int, int> _dailyCounts = {};

  @override
  void initState() {
    super.initState();
    _loadAnalysisData();
  }

  Future<void> _loadAnalysisData() async {
    if (!_isLoading) {
      setState(() => _isLoading = true);
    }

    try {
      // PERINGATAN: Kueri berat! Membaca semua dokumen di koleksi.
      final snapshot = await _firestore.collection('violation_reports').get();

      final Map<String, int> violationCounter = {};
      final Map<int, int> hourlyCounter = {};
      final Map<int, int> dailyCounter = {};

      for (int i = 0; i < 24; i++) {
        hourlyCounter[i] = 0;
      }
      for (int i = 1; i <= 7; i++) {
        dailyCounter[i] = 0;
      }

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) {
          continue;
        }

        final description = data['violationDescription'] as String?;
        if (description != null) {
          violationCounter[description] =
              (violationCounter[description] ?? 0) + 1;
        }

        final timestamp = data['violationDate'] as Timestamp?;
        if (timestamp != null) {
          final date = timestamp.toDate();
          final hour = date.hour; // Jam (0-23)
          final dayOfWeek = date.weekday; // Hari (1=Senin, 7=Minggu)

          hourlyCounter[hour] = (hourlyCounter[hour] ?? 0) + 1;
          dailyCounter[dayOfWeek] = (dailyCounter[dayOfWeek] ?? 0) + 1;
        }
      }

      var sortedViolations = violationCounter.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      _topViolations =
          Map.fromEntries(sortedViolations.take(10)); // Ambil Top 10

      if (mounted) {
        setState(() {
          _hourlyCounts = hourlyCounter;
          _dailyCounts = dailyCounter;
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Error memuat data analisis: $e");
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Gagal memuat data analisis: $e'),
              backgroundColor: colorError),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // --- PERUBAHAN: Hapus Scaffold dan AppBar ---
    return Container(
      color: colorBackground, // Ganti backgroundColor Scaffold
      child: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Memuat dan menganalisis semua data laporan...',
                      style: TextStyle(fontSize: 16, color: Colors.black54)),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- BAGIAN TOP 10 PELANGGARAN ---
                  _buildSectionTitle('Top 10 Pelanggaran Terbanyak'),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 350,
                    child: Card(
                      elevation: 2,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: _buildTopViolationsChart(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // --- BAGIAN JAM & HARI RAWAN ---
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // --- JAM RAWAN ---
                      Expanded(
                        child: Column(
                          children: [
                            _buildSectionTitle('Analisis Jam Rawan'),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 300,
                              child: Card(
                                elevation: 2,
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: _buildHourlyChart(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      // --- HARI RAWAN ---
                      Expanded(
                        child: Column(
                          children: [
                            _buildSectionTitle('Analisis Hari Rawan'),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 300,
                              child: Card(
                                elevation: 2,
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: _buildDailyChart(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
    // --- AKHIR PERUBAHAN ---
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: Color(0xFF333333)),
    );
  }

  // --- WIDGET PIE CHART (Top 10 Pelanggaran) ---
  Widget _buildTopViolationsChart() {
    if (_topViolations.isEmpty) {
      return const Center(child: Text('Tidak ada data.'));
    }

    List<PieChartSectionData> sections = [];
    int i = 0;
    double total = _topViolations.values.fold(0, (prev, e) => prev + e);

    _topViolations.forEach((description, count) {
      final isTouched = false;
      // ignore: dead_code
      final double fontSize = isTouched ? 16 : 12;
      // ignore: dead_code
      final double radius = isTouched ? 110 : 100;
      final double percentage = (count / total) * 100;

      final color = Colors.primaries[i % Colors.primaries.length].shade400;
      i++;

      sections.add(PieChartSectionData(
        color: color,
        value: count.toDouble(),
        title: '${percentage.toStringAsFixed(1)}%',
        radius: radius,
        titleStyle: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            shadows: [
              Shadow(color: Colors.black.withOpacity(0.5), blurRadius: 2)
            ]),
        badgeWidget: Text(description,
            style: const TextStyle(fontSize: 10, color: Colors.black54)),
        badgePositionPercentageOffset: 1.2,
      ));
    });

    return PieChart(
      PieChartData(
        pieTouchData: PieTouchData(
          touchCallback: (FlTouchEvent event, pieTouchResponse) {
            // Interaktif
          },
        ),
        borderData: FlBorderData(show: false),
        sectionsSpace: 2,
        centerSpaceRadius: 40,
        sections: sections,
      ),
    );
  }

  // --- WIDGET BAR CHART (Jam Rawan) ---
  Widget _buildHourlyChart() {
    if (_hourlyCounts.isEmpty) {
      return const Center(child: Text('Tidak ada data.'));
    }

    List<BarChartGroupData> barGroups = [];
    for (int i = 6; i <= 15; i++) {
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
                toY: _hourlyCounts[i]?.toDouble() ?? 0,
                color: colorPrimary,
                width: 16,
                borderRadius: BorderRadius.circular(4)),
          ],
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        barTouchData: BarTouchData(enabled: true),
        titlesData: FlTitlesData(
          leftTitles:
              AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                // (V1.1) Perbaikan constructor
                return SideTitleWidget(
                  meta: meta,
                  space: 4,
                  child: Text(value.toInt().toString().padLeft(2, '0')),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        gridData:
            FlGridData(show: true, drawVerticalLine: false, horizontalInterval: 5),
        barGroups: barGroups,
      ),
    );
  }

  // --- WIDGET BAR CHART (Hari Rawan) ---
  Widget _buildDailyChart() {
    if (_dailyCounts.isEmpty) {
      return const Center(child: Text('Tidak ada data.'));
    }

    final List<String> days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    List<BarChartGroupData> barGroups = [];

    for (int i = 1; i <= 7; i++) {
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
                toY: _dailyCounts[i]?.toDouble() ?? 0,
                color: colorAccent,
                width: 16,
                borderRadius: BorderRadius.circular(4)),
          ],
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        barTouchData: BarTouchData(enabled: true),
        titlesData: FlTitlesData(
          leftTitles:
              AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                // (V1.1) Perbaikan constructor
                return SideTitleWidget(
                  meta: meta,
                  space: 4,
                  child: Text(days[value.toInt() - 1]), // index 0-6
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        gridData:
            FlGridData(show: true, drawVerticalLine: false, horizontalInterval: 5),
        barGroups: barGroups,
      ),
    );
  }
}