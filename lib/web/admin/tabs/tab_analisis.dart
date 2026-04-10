// File: lib/web/admin/tabs/tab_analisis.dart
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sipijar/web/app_colors.dart';
import 'package:sipijar/web/utils/skeleton_loader.dart';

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

  Map<String, int> _topViolations = {};
  Map<int, int> _dailyCounts = {}; 
  int _totalCasesInPeriod = 0; 
  int _criticalStudentsCount = 0;
  int _touchedIndex = -1;

  StreamSubscription? _reportSub;
  StreamSubscription? _studentSub;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDateRange = DateTimeRange(
      start: DateTime(now.year, now.month, 1), 
      end: DateTime(now.year, now.month + 1, 0)
    );
    _startRealtimeSync();
  }

  @override
  void dispose() {
    _reportSub?.cancel();
    _studentSub?.cancel();
    super.dispose();
  }

  void _startRealtimeSync() {
    _reportSub = _firestore
        .collection('violation_reports')
        .orderBy('violationDate', descending: true)
        .limit(2000)
        .snapshots(includeMetadataChanges: true)
        .listen((snap) {
      if (mounted) {
        setState(() {
          _allReportsRaw = snap.docs;
          _processDataByDateRange();
          _isLoading = false; 
        });
      }
    });

    _studentSub = _firestore
        .collection('students')
        .where('totalViolationPoints', isGreaterThanOrEqualTo: 61)
        .snapshots(includeMetadataChanges: true)
        .listen((snap) {
      if (mounted) {
        setState(() => _criticalStudentsCount = snap.docs.length);
      }
    });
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
          dailyCounts[date.day] = (dailyCounts[date.day] ?? 0) + 1;
        }
      }
    }

    var sortedViolations = violationCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)); 
    setState(() {
      _topViolations = Map.fromEntries(sortedViolations.take(5));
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
        return Theme(data: ThemeData.light().copyWith(colorScheme: const ColorScheme.light(primary: colorPrimary)), child: child!);
      },
    );
    if (picked != null && picked != _selectedDateRange) {
      setState(() => _selectedDateRange = picked);
      _processDataByDateRange(); 
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    if (_isLoading) return _buildSkeletonDashboard(); 

    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Ikhtisar Dasbor", style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: colorOnSurface)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Text("Metrik kedisiplinan sekolah untuk ", style: TextStyle(color: colorOnSurfaceVariant)),
                      Text("${DateFormat('MMMM yyyy', 'id_ID').format(_selectedDateRange.start)}.", style: const TextStyle(fontWeight: FontWeight.bold, color: colorPrimary)),
                    ],
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: _pickDateRange,
                icon: const Icon(Icons.calendar_today, size: 16),
                label: const Text("Ubah Periode"),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorOnSurface,
                  backgroundColor: colorSurfaceContainerLowest,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  side: const BorderSide(color: colorOutlineVariant, width: 0.5),
                ),
              )
            ],
          ),
          const SizedBox(height: 32),

          Row(
            children: [
              _buildStatCard(
                title: "Total Kasus Aktif",
                value: "$_totalCasesInPeriod",
                icon: Icons.assignment_late_rounded,
                iconColor: colorPrimary,
                bgColor: colorPrimary.withValues(alpha: 0.1),
              ),
              const SizedBox(width: 24),
              _buildStatCard(
                title: "Siswa Peringatan Kritis",
                value: "$_criticalStudentsCount",
                icon: Icons.warning_rounded,
                iconColor: colorError,
                bgColor: colorErrorContainer,
              ),
              const SizedBox(width: 24),
              _buildStatCard(
                title: "Pelanggaran Teratas",
                value: _topViolations.isNotEmpty ? _topViolations.keys.first : "-",
                subtitle: _topViolations.isNotEmpty ? "${_topViolations.values.first} kasus tercatat" : "Belum ada data",
                icon: Icons.stars_rounded,
                iconColor: colorPrimaryContainer,
                bgColor: colorPrimaryContainer.withValues(alpha: 0.1),
                isTopTrend: true,
              ),
            ],
          ),
          const SizedBox(height: 32),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: _buildBarChart()),
              const SizedBox(width: 24),
              Expanded(flex: 2, child: _buildCategoriesList()),
            ],
          ),
          const SizedBox(height: 32),
          _buildRecentSubmissions(),
        ],
      ),
    );
  }

  Widget _buildSkeletonDashboard() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonUI(width: 300, height: 40),
          const SizedBox(height: 8),
          const SkeletonUI(width: 400, height: 20),
          const SizedBox(height: 32),
          Row(
            children: List.generate(3, (index) => Expanded(
              child: Container(
                margin: EdgeInsets.only(right: index < 2 ? 24 : 0),
                height: 160,
                decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16)),
                padding: const EdgeInsets.all(24),
                child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SkeletonUI(width: 40, height: 40), Spacer(), SkeletonUI(width: 120, height: 16), SizedBox(height: 8), SkeletonUI(width: 80, height: 32),
                ]),
              ),
            )),
          ),
          const SizedBox(height: 32),
          Row(
            children: [
              Expanded(flex: 3, child: SkeletonUI(height: 380, borderRadius: BorderRadius.circular(16))),
              const SizedBox(width: 24),
              Expanded(flex: 2, child: SkeletonUI(height: 380, borderRadius: BorderRadius.circular(16))),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildStatCard({required String title, required String value, required IconData icon, required Color iconColor, required Color bgColor, String? subtitle, bool isTopTrend = false}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: colorSurfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: iconColor)),
                if (isTopTrend)
                  const Text("TREN TERATAS", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: colorOutline, letterSpacing: 1.5))
              ],
            ),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: colorOnSurfaceVariant)),
            const SizedBox(height: 8),
            
            // --- PERBAIKAN UI DI SINI ---
            // Menggunakan tinggi tetap 50px agar tinggi ketiga kartu tetap sejajar
            // dan font mengecil jika berupa teks panjang
            SizedBox(
              height: 50, 
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  value, 
                  style: TextStyle(
                    fontSize: isTopTrend ? 16 : 32, // Font 16 untuk teks, 32 untuk angka
                    fontWeight: FontWeight.w900, 
                    color: colorOnSurface,
                    height: isTopTrend ? 1.4 : 1.0, // Memberi jarak baris yang nyaman dibaca
                  ), 
                  maxLines: isTopTrend ? 2 : 1, // Mengizinkan 2 baris untuk teks panjang
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            
            if (subtitle != null) ...[
              const SizedBox(height: 4), 
              Text(subtitle, style: const TextStyle(fontSize: 12, color: colorOutline))
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBarChart() {
    return Container(
      height: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Tren Pelanggaran Harian", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: colorOnSurface)),
          const Text("Periode bulan yang dipilih", style: TextStyle(fontSize: 12, color: colorOnSurfaceVariant)),
          const SizedBox(height: 32),
          Expanded(
            child: BarChart(
              BarChartData(
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem('${rod.toY.toInt()} Kasus', const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                  touchCallback: (FlTouchEvent event, barTouchResponse) {
                    setState(() {
                      if (!event.isInterestedForInteractions || barTouchResponse == null || barTouchResponse.spot == null) {
                        _touchedIndex = -1; return;
                      }
                      _touchedIndex = barTouchResponse.spot!.touchedBarGroupIndex;
                    });
                  },
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (val, meta) => Padding(padding: const EdgeInsets.only(top: 8), child: Text(val.toInt().toString(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: colorOutline))))),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: false),
                barGroups: _generateBarGroups(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<BarChartGroupData> _generateBarGroups() {
    List<BarChartGroupData> groups = [];
    int maxDays = _selectedDateRange.end.difference(_selectedDateRange.start).inDays + 1;
    if (maxDays > 31) maxDays = 31; 
    for (int i = 1; i <= maxDays; i++) {
      int count = _dailyCounts[i] ?? 0;
      groups.add(BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: count.toDouble(),
            color: _touchedIndex == (i - 1) ? colorPrimaryContainer : colorPrimary.withValues(alpha: 0.8),
            width: 14,
            borderRadius: BorderRadius.circular(4),
            backDrawRodData: BackgroundBarChartRodData(show: true, toY: 15, color: colorPrimary.withValues(alpha: 0.05)),
          ),
        ],
      ));
    }
    return groups;
  }

  Widget _buildCategoriesList() {
    final List<Color> chartColors = [colorPrimary, colorPrimaryContainer, colorSecondary, colorError, colorOutline];
    return Container(
      height: 380,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(16), border: Border.all(color: colorOutlineVariant.withValues(alpha: 0.3))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Kategori Pelanggaran", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: colorOnSurface)),
          const Text("Rincian 5 teratas", style: TextStyle(fontSize: 12, color: colorOnSurfaceVariant)),
          const SizedBox(height: 24),
          if (_topViolations.isEmpty)
            const Expanded(child: Center(child: Text("Tidak ada data", style: TextStyle(color: colorOutline))))
          else
            Expanded(
              child: ListView.separated(
                itemCount: _topViolations.length,
                separatorBuilder: (context, index) => const Divider(height: 24, color: colorOutlineVariant),
                itemBuilder: (context, index) {
                  String key = _topViolations.keys.elementAt(index);
                  int val = _topViolations.values.elementAt(index);
                  double percentage = _totalCasesInPeriod > 0 ? (val / _totalCasesInPeriod) * 100 : 0;
                  return Row(
                    children: [
                      Container(width: 10, height: 10, decoration: BoxDecoration(color: chartColors[index % chartColors.length], shape: BoxShape.circle)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(key, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colorOnSurface))),
                      Text("${percentage.toStringAsFixed(1)}%", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: colorOnSurface)),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentSubmissions() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: colorSurfaceContainerLow, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Laporan Pelanggaran Terbaru", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: colorOnSurface)),
          const SizedBox(height: 16),
          if (_allReportsRaw.isEmpty)
             const Text("Belum ada laporan.", style: TextStyle(color: colorOutline))
          else
             ..._allReportsRaw.take(5).map((doc) {
               final data = doc.data() as Map<String, dynamic>;
               final date = (data['violationDate'] as Timestamp).toDate();
               return Container(
                 margin: const EdgeInsets.only(bottom: 12),
                 padding: const EdgeInsets.all(16),
                 decoration: BoxDecoration(color: colorSurfaceContainerLowest, borderRadius: BorderRadius.circular(12)),
                 child: Row(
                   children: [
                     CircleAvatar(backgroundColor: colorPrimary.withValues(alpha: 0.1), child: const Icon(Icons.person, color: colorPrimary, size: 20)),
                     const SizedBox(width: 16),
                     Expanded(
                       child: Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           Text(data['studentName'] ?? '-', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: colorOnSurface)),
                           Text("Kelas: ${data['className']}", style: const TextStyle(fontSize: 11, color: colorOnSurfaceVariant)),
                         ],
                       ),
                     ),
                     Column(
                       crossAxisAlignment: CrossAxisAlignment.end,
                       children: [
                         Container(
                           padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                           decoration: BoxDecoration(color: colorErrorContainer.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(20)),
                           child: Text(data['violationCategory'] ?? 'Pelanggaran', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: colorError)),
                         ),
                         const SizedBox(height: 4),
                         Text(DateFormat('dd MMM yyyy, HH:mm').format(date), style: const TextStyle(fontSize: 10, color: colorOnSurfaceVariant, fontWeight: FontWeight.w600)),
                       ],
                     )
                   ],
                 ),
               );
             }),
        ],
      ),
    );
  }
}