// File: lib/web/admin/tabs/tab_analisis.dart
// VERSI 3.1 (CUSTOM LOADING LOTTIE)
// Perbaikan:
// 1. Menggunakan GlobalLoader.show()/.hide() untuk animasi loading custom.
// 2. Menghapus CircularProgressIndicator bawaan di UI.

// ignore_for_file: avoid_print, curly_braces_in_flow_control_structures, deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/frontend/app_colors.dart';
import 'package:sipijar/web/utils/global_loader.dart'; // <--- IMPORT GLOBAL LOADER

class TabAnalisis extends StatefulWidget {
  const TabAnalisis({super.key});

  @override
  State<TabAnalisis> createState() => _TabAnalisisState();
}

class _TabAnalisisState extends State<TabAnalisis> with AutomaticKeepAliveClientMixin {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = true;
  List<DocumentSnapshot> _allReportsRaw = []; 
  late DateTimeRange _selectedDateRange;

  // Hasil Analisis
  Map<String, int> _topViolations = {};
  Map<int, int> _dailyCounts = {}; 
  int _totalCasesInPeriod = 0; 
  
  int _touchedIndex = -1;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final endOfMonth = DateTime(now.year, now.month + 1, 0); 
    _selectedDateRange = DateTimeRange(start: startOfMonth, end: endOfMonth);

    _fetchAllDataAndProcess();
  }

  Future<void> _fetchAllDataAndProcess() async {
    // 1. TAMPILKAN CUSTOM LOADER JIKA DATA KOSONG (INIT)
    if (_allReportsRaw.isEmpty) {
      GlobalLoader.show();
      if (mounted) setState(() => _isLoading = true);
    }

    try {
      final query = _firestore
          .collection('violation_reports')
          .orderBy('violationDate', descending: true)
          .limit(2000);

      // LANGKAH A: Coba ambil dari Cache Browser dulu (Super Cepat)
      try {
        final cacheSnap = await query.get(const GetOptions(source: Source.cache));
        if (cacheSnap.docs.isNotEmpty) {
          if (mounted) {
            setState(() {
              _allReportsRaw = cacheSnap.docs;
              _processDataByDateRange();
              _isLoading = false; 
            });
            // Jika sukses load cache, sembunyikan loader sementara
            GlobalLoader.hide();
            print("Loaded from Cache (${cacheSnap.docs.length} docs)");
          }
        }
      } catch (e) {
        print("Cache miss, fetching server...");
      }

      // LANGKAH B: Ambil dari Server untuk memastikan data terbaru (Background)
      final serverSnap = await query.get(const GetOptions(source: Source.server));
      
      if (mounted) {
        setState(() {
          _allReportsRaw = serverSnap.docs;
          _processDataByDateRange();
          _isLoading = false;
        });
        print("Loaded from Server (${serverSnap.docs.length} docs)");
      }

    } catch (e) {
      print("Error fetching analysis: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
      // 2. PASTIKAN LOADER SEMBUNYI
      GlobalLoader.hide();
    }
  }

  void _processDataByDateRange() {
    Map<String, int> violationCounts = {};
    Map<int, int> dailyCounts = {};
    int totalCounter = 0; 

    DateTime start = DateTime(_selectedDateRange.start.year, _selectedDateRange.start.month, _selectedDateRange.start.day);
    DateTime end = DateTime(_selectedDateRange.end.year, _selectedDateRange.end.month, _selectedDateRange.end.day, 23, 59, 59);

    for (var doc in _allReportsRaw) {
      final data = doc.data() as Map<String, dynamic>;
      final Timestamp? ts = data['violationDate'];
      
      if (ts != null) {
        DateTime date = ts.toDate();
        
        if (date.isAfter(start) && date.isBefore(end)) {
          totalCounter++; 

          String desc = data['violationDescription'] ?? 'Lainnya';
          violationCounts[desc] = (violationCounts[desc] ?? 0) + 1;

          int day = date.day;
          dailyCounts[day] = (dailyCounts[day] ?? 0) + 1;
        }
      }
    }

    var sortedViolations = violationCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value)); 

    setState(() {
      _topViolations = Map.fromEntries(sortedViolations.take(10));
      _dailyCounts = dailyCounts;
      _totalCasesInPeriod = totalCounter; 
    });
  }

  Future<void> _pickDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _selectedDateRange,
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: colorPrimary,
            colorScheme: const ColorScheme.light(primary: colorPrimary),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != _selectedDateRange) {
      setState(() {
        _selectedDateRange = picked;
      });
      _processDataByDateRange(); 
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    // GANTI CircularProgressIndicator DENGAN SizedBox
    if (_isLoading) return const SizedBox.shrink(); 

    String startDateStr = DateFormat('dd MMM yyyy', 'id_ID').format(_selectedDateRange.start);
    String endDateStr = DateFormat('dd MMM yyyy', 'id_ID').format(_selectedDateRange.end);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // HEADER FILTER
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month, color: colorPrimary),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Rentang Waktu Analisis", style: TextStyle(fontSize: 12, color: Colors.grey)),
                      Text("$startDateStr - $endDateStr", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: _pickDateRange,
                    icon: const Icon(Icons.edit_calendar, color: Colors.white, size: 18),
                    label: const Text("Ubah Tanggal", style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(backgroundColor: colorPrimary),
                  )
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 24),

          // --- KARTU TOTAL KASUS ---
          Row(
            children: [
              Expanded(
                child: Card(
                  color: colorPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    child: Column(
                      children: [
                        const Text("TOTAL KASUS", style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(
                          "$_totalCasesInPeriod",
                          style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        const Text("Dalam periode yang dipilih", style: TextStyle(color: Colors.white54, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Card(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    child: Column(
                      children: [
                        const Text("JENIS PELANGGARAN", style: TextStyle(color: Colors.black54, fontSize: 14, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(
                          "${_topViolations.length}",
                          style: const TextStyle(color: colorPrimary, fontSize: 36, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        const Text("Variasi pelanggaran unik", style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // BAGIAN CHART & TOP LIST
          LayoutBuilder(
            builder: (context, constraints) {
              bool isWide = constraints.maxWidth > 900;
              
              return Flex(
                direction: isWide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // GRAFIK
                  Container(
                    width: isWide ? constraints.maxWidth * 0.6 : double.infinity,
                    height: 400,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 5)]),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Tren Harian", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 20),
                        Expanded(
                          child: BarChart(
                            BarChartData(
                              barTouchData: BarTouchData(
                                touchTooltipData: BarTouchTooltipData(
                                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                                    return BarTooltipItem(
                                      '${rod.toY.toInt()} Kasus',
                                      const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                    );
                                  },
                                ),
                                touchCallback: (FlTouchEvent event, barTouchResponse) {
                                  setState(() {
                                    if (!event.isInterestedForInteractions || barTouchResponse == null || barTouchResponse.spot == null) {
                                      _touchedIndex = -1;
                                      return;
                                    }
                                    _touchedIndex = barTouchResponse.spot!.touchedBarGroupIndex;
                                  });
                                },
                              ),
                              titlesData: FlTitlesData(
                                show: true,
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (double value, TitleMeta meta) {
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 8.0),
                                        child: Text(value.toInt().toString(), style: const TextStyle(fontSize: 10)),
                                      );
                                    },
                                  ),
                                ),
                                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 30)),
                                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              borderData: FlBorderData(show: false),
                              barGroups: _generateBarGroups(),
                              gridData: FlGridData(show: true, drawVerticalLine: false),
                            ),
                          ),
                        ),
                        const Center(child: Padding(
                          padding: EdgeInsets.only(top: 8.0),
                          child: Text("Tanggal", style: TextStyle(fontSize: 12, color: Colors.grey)),
                        )),
                      ],
                    ),
                  ),

                  if (isWide) const SizedBox(width: 24) else const SizedBox(height: 24),

                  // TOP LIST
                  Container(
                    width: isWide ? constraints.maxWidth * 0.38 : double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.grey.shade200, blurRadius: 5)]),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Top 10 Pelanggaran", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 16),
                        if (_topViolations.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Text("Tidak ada data pada periode ini."),
                          )
                        else
                          ..._topViolations.entries.map((e) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
                                    child: Text("${e.value}", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange.shade800)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w500))),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  List<BarChartGroupData> _generateBarGroups() {
    List<BarChartGroupData> groups = [];
    int daysInMonth = _selectedDateRange.end.difference(_selectedDateRange.start).inDays + 1;
    int maxDays = daysInMonth > 31 ? 31 : daysInMonth; 

    for (int i = 1; i <= maxDays; i++) {
      int count = _dailyCounts[i] ?? 0;
      
      groups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: count.toDouble(),
              color: _touchedIndex == (i - 1) ? Colors.orange : colorPrimary,
              width: 12,
              borderRadius: BorderRadius.circular(4),
              backDrawRodData: BackgroundBarChartRodData(show: true, toY: 20, color: Colors.grey.shade100),
            ),
          ],
        ),
      );
    }
    return groups;
  }
}