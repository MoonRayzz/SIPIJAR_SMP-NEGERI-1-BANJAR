// File: lib/frontend/web/web_analysis_page.dart
// VERSI 2.0 (FITUR FILTER TANGGAL)
// 1. Menambahkan fitur Filter Rentang Waktu (Date Range Picker).
// 2. Mengoptimalkan performa: Data diambil 1x dari Firestore (_fetchAllReports),
//    lalu pemfilteran dilakukan di memori (_calculateStatistics) agar instan.
// 3. Menambahkan UI 'Filter Section' di bagian atas halaman.
// 4. Default filter otomatis ter-set ke "Bulan Ini".

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart'; // Untuk format tanggal
import 'package:sipijar/frontend/app_colors.dart'; // Pastikan path benar

class WebAnalysisPage extends StatefulWidget {
  const WebAnalysisPage({super.key});

  @override
  State<WebAnalysisPage> createState() => _WebAnalysisPageState();
}

class _WebAnalysisPageState extends State<WebAnalysisPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = true;

  // Cache semua data laporan (mentah) agar tidak perlu request ulang
  List<DocumentSnapshot> _allReportsRaw = [];

  // State untuk Filter Tanggal
  late DateTimeRange _selectedDateRange;

  // Data Hasil Analisis (yang ditampilkan di chart)
  Map<String, int> _topViolations = {};
  Map<int, int> _hourlyCounts = {};
  Map<int, int> _dailyCounts = {};

  // State untuk interaksi Pie Chart
  int _touchedIndex = -1;

  @override
  void initState() {
    super.initState();
    // Default filter: Bulan Ini (Tanggal 1 s/d Hari ini/Akhir bulan)
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(now.year, now.month + 1, 0); // Akhir bulan
    
    _selectedDateRange = DateTimeRange(start: startOfMonth, end: endOfMonth);

    _fetchAllReports();
  }

  // 1. AMBIL SEMUA DATA (HANYA SEKALI)
  Future<void> _fetchAllReports() async {
    setState(() => _isLoading = true);
    try {
      // Ambil semua data (berat di awal, tapi cepat setelahnya)
      final snapshot = await _firestore.collection('violation_reports').get();
      _allReportsRaw = snapshot.docs;
      
      // Setelah data dapat, langsung hitung statistik
      _calculateStatistics();

    } catch (e) {
      print("Error memuat data analisis: $e");
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // 2. HITUNG ULANG STATISTIK (BERDASARKAN FILTER)
  void _calculateStatistics() {
    // Reset counter
    final Map<String, int> violationCounter = {};
    final Map<int, int> hourlyCounter = {};
    final Map<int, int> dailyCounter = {};

    for (int i = 0; i < 24; i++) hourlyCounter[i] = 0;
    for (int i = 1; i <= 7; i++) dailyCounter[i] = 0;

    // Filter Rentang Waktu (Termasuk hari terakhir, jadi kita set ke 23:59:59)
    DateTime start = _selectedDateRange.start;
    DateTime end = _selectedDateRange.end.add(const Duration(days: 1)).subtract(const Duration(seconds: 1));

    // Loop data yang sudah ada di memori
    for (var doc in _allReportsRaw) {
      final data = doc.data() as Map<String, dynamic>?;
      if (data == null) continue;

      final timestamp = data['violationDate'] as Timestamp?;
      if (timestamp == null) continue;

      final date = timestamp.toDate();

      // CEK FILTER: Apakah tanggal laporan masuk dalam rentang?
      if (date.isAfter(start) && date.isBefore(end)) {
        
        // A. Hitung Top Pelanggaran
        final description = data['violationDescription'] as String?;
        if (description != null) {
          violationCounter[description] = (violationCounter[description] ?? 0) + 1;
        }

        // B. Hitung Jam & Hari
        hourlyCounter[date.hour] = (hourlyCounter[date.hour] ?? 0) + 1;
        dailyCounter[date.weekday] = (dailyCounter[date.weekday] ?? 0) + 1;
      }
    }

    // C. Sorting Top 10
    var sortedViolations = violationCounter.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    
    if (mounted) {
      setState(() {
        _topViolations = Map.fromEntries(sortedViolations.take(10));
        _hourlyCounts = hourlyCounter;
        _dailyCounts = dailyCounter;
        _isLoading = false;
      });
    }
  }

  // 3. FUNGSI GANTI TANGGAL
  Future<void> _pickDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)), // Bisa lihat masa depan (jika ada data test)
      initialDateRange: _selectedDateRange,
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: colorPrimary,
            colorScheme: ColorScheme.light(primary: colorPrimary),
            buttonTheme: const ButtonThemeData(textTheme: ButtonTextTheme.primary),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != _selectedDateRange) {
      setState(() {
        _selectedDateRange = picked;
      });
      // Hitung ulang tanpa fetch ke internet lagi!
      _calculateStatistics();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Format tampilan tanggal
    String startDateStr = DateFormat('d MMM yyyy', 'id_ID').format(_selectedDateRange.start);
    String endDateStr = DateFormat('d MMM yyyy', 'id_ID').format(_selectedDateRange.end);

    return Container(
      color: colorBackground,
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
                  // --- HEADER & FILTER SECTION (BARU) ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Analisis Statistik', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF333333))),
                          Text('Data internal Bimbingan Konseling', style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                      
                      // Tombol Filter
                      Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        child: InkWell(
                          onTap: _pickDateRange,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: Row(
                              children: [
                                const Icon(Icons.date_range, color: colorPrimary),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Rentang Waktu', style: TextStyle(fontSize: 10, color: Colors.grey)),
                                    Text('$startDateStr - $endDateStr', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  ],
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_drop_down, color: Colors.grey),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // --- BAGIAN TOP 10 PELANGGARAN ---
                  _buildSectionTitle('Top 10 Pelanggaran Terbanyak'),
                  const SizedBox(height: 16),
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: LayoutBuilder(builder: (context, constraints) {
                        if (constraints.maxWidth > 800) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 2, child: AspectRatio(aspectRatio: 1, child: _buildTopViolationsPieChart())),
                              const SizedBox(width: 40),
                              Expanded(flex: 3, child: _buildTopViolationsLegend()),
                            ],
                          );
                        } else {
                          return Column(
                            children: [
                              SizedBox(height: 300, child: _buildTopViolationsPieChart()),
                              const SizedBox(height: 24),
                              _buildTopViolationsLegend(),
                            ],
                          );
                        }
                      }),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // --- BAGIAN JAM & HARI RAWAN ---
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth > 900) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildChartContainer('Analisis Jam Rawan', _buildHourlyChart())),
                            const SizedBox(width: 24),
                            Expanded(child: _buildChartContainer('Analisis Hari Rawan', _buildDailyChart())),
                          ],
                        );
                      } else {
                        return Column(
                          children: [
                            _buildChartContainer('Analisis Jam Rawan', _buildHourlyChart()),
                            const SizedBox(height: 24),
                            _buildChartContainer('Analisis Hari Rawan', _buildDailyChart()),
                          ],
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 50),
                ],
              ),
            ),
    );
  }

  // --- WIDGET HELPER ---

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF333333)),
    );
  }

  Widget _buildChartContainer(String title, Widget chart) {
    return Column(
      children: [
        _buildSectionTitle(title),
        const SizedBox(height: 16),
        SizedBox(
          height: 350,
          child: Card(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: chart,
            ),
          ),
        ),
      ],
    );
  }

  // --- KOMPONEN PIE CHART ---
  Widget _buildTopViolationsPieChart() {
    if (_topViolations.isEmpty) {
      return const Center(child: Text('Tidak ada data pada periode ini.'));
    }

    double total = _topViolations.values.fold(0, (prev, e) => prev + e);
    int i = 0;

    return PieChart(
      PieChartData(
        pieTouchData: PieTouchData(
          touchCallback: (FlTouchEvent event, pieTouchResponse) {
            setState(() {
              if (!event.isInterestedForInteractions ||
                  pieTouchResponse == null ||
                  pieTouchResponse.touchedSection == null) {
                _touchedIndex = -1;
                return;
              }
              _touchedIndex = pieTouchResponse.touchedSection!.touchedSectionIndex;
            });
          },
        ),
        borderData: FlBorderData(show: false),
        sectionsSpace: 2,
        centerSpaceRadius: 40,
        sections: _topViolations.entries.map((entry) {
          final isTouched = i == _touchedIndex;
          final double fontSize = isTouched ? 20 : 14;
          final double radius = isTouched ? 110 : 100;
          final double percentage = (entry.value / total) * 100;
          final color = Colors.primaries[i % Colors.primaries.length];
          i++;

          return PieChartSectionData(
            color: color,
            value: entry.value.toDouble(),
            title: '${percentage.toStringAsFixed(1)}%',
            radius: radius,
            titleStyle: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              shadows: [Shadow(color: Colors.black.withOpacity(0.5), blurRadius: 2)],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTopViolationsLegend() {
    if (_topViolations.isEmpty) return const SizedBox.shrink();

    int i = 0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _topViolations.entries.map((entry) {
        final color = Colors.primaries[i % Colors.primaries.length];
        i++;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6.0),
          child: Row(
            children: [
              Container(
                width: 16, height: 16,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(color: Colors.black87, fontSize: 14),
                    children: [
                      TextSpan(text: '${entry.key} ', style: const TextStyle(fontWeight: FontWeight.w500)),
                      TextSpan(text: '(${entry.value} kasus)', style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // --- KOMPONEN BAR CHART ---
  Widget _buildHourlyChart() {
    if (_hourlyCounts.isEmpty) return const Center(child: Text('Tidak ada data.'));
    // Cek apakah semua data 0
    bool allZero = _hourlyCounts.values.every((element) => element == 0);
    if(allZero) return const Center(child: Text('Belum ada data jam pada periode ini.'));

    List<BarChartGroupData> barGroups = [];
    for (int i = 6; i <= 15; i++) {
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
                toY: _hourlyCounts[i]?.toDouble() ?? 0,
                color: colorPrimary,
                width: 22,
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(6), topRight: Radius.circular(6))),
          ],
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (group) => Colors.blueGrey,
            tooltipPadding: const EdgeInsets.all(8),
            tooltipMargin: 8,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              return BarTooltipItem(
                '${rod.toY.toInt()} Kasus',
                const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 30)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                return SideTitleWidget(
                  meta: meta, space: 8,
                  child: Text(value.toInt().toString().padLeft(2, '0'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true, drawVerticalLine: false, horizontalInterval: 1,
          getDrawingHorizontalLine: (value) => FlLine(color: Colors.grey.shade200, strokeWidth: 1),
        ),
        barGroups: barGroups,
      ),
    );
  }

  Widget _buildDailyChart() {
    if (_dailyCounts.isEmpty) return const Center(child: Text('Tidak ada data.'));
    bool allZero = _dailyCounts.values.every((element) => element == 0);
    if(allZero) return const Center(child: Text('Belum ada data hari pada periode ini.'));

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
                width: 22,
                borderRadius: const BorderRadius.only(topLeft: Radius.circular(6), topRight: Radius.circular(6))),
          ],
        ),
      );
    }

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (group) => Colors.blueGrey,
            tooltipPadding: const EdgeInsets.all(8),
            tooltipMargin: 8,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              return BarTooltipItem(
                '${rod.toY.toInt()} Kasus',
                const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 30)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (double value, TitleMeta meta) {
                return SideTitleWidget(
                  meta: meta, space: 8,
                  child: Text(days[value.toInt() - 1], style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true, drawVerticalLine: false, horizontalInterval: 1,
          getDrawingHorizontalLine: (value) => FlLine(color: Colors.grey.shade200, strokeWidth: 1),
        ),
        barGroups: barGroups,
      ),
    );
  }
}