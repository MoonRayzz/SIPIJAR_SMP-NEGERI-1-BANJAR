// File: frontend/violation_chart.dart

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sipijar/frontend/app_colors.dart';

class ViolationChart extends StatelessWidget {
  // Menerima data yang sudah diolah dari dashboard
  final List<FlSpot> spots;
  final List<String> bottomTitles;
  final double maxY;

  const ViolationChart({
    super.key,
    required this.spots,
    required this.bottomTitles,
    required this.maxY,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1.7,
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.only(right: 24, left: 12, top: 24, bottom: 12),
          child: spots.isEmpty
              ? const Center(child: Text("Belum ada data pelanggaran."))
              : LineChart(mainData()),
        ),
      ),
    );
  }

  Widget bottomTitleWidgets(double value, TitleMeta meta) {
    const style = TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black54);
    if (value.toInt() < bottomTitles.length) {
      return SideTitleWidget(meta: meta, child: Text(bottomTitles[value.toInt()], style: style));
    }
    return Container();
  }

  Widget leftTitleWidgets(double value, TitleMeta meta) {
    const style = TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.black54);
    if (value % 5 == 0) {
      return SideTitleWidget(meta: meta, child: Text(value.toInt().toString(), style: style));
    }
    return Container();
  }

  LineChartData mainData() {
    return LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: true,
        horizontalInterval: 5,
        getDrawingHorizontalLine: (value) => FlLine(color: colorAccent.withOpacity(0.2), strokeWidth: 1),
        getDrawingVerticalLine: (value) => FlLine(color: colorAccent.withOpacity(0.2), strokeWidth: 1),
      ),
      titlesData: FlTitlesData(
        show: true,
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(showTitles: true, reservedSize: 30, interval: 1, getTitlesWidget: bottomTitleWidgets),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(showTitles: true, reservedSize: 32, interval: 5, getTitlesWidget: leftTitleWidgets),
        ),
      ),
      borderData: FlBorderData(show: false),
      minX: 0,
      maxX: 5, // 6 bulan (index 0-5)
      minY: 0,
      maxY: maxY, // Batas atas dinamis
      lineBarsData: [
        LineChartBarData(
          spots: spots, // Menggunakan data dinamis
          isCurved: true,
          gradient: const LinearGradient(colors: [colorAccent, colorPrimary]),
          barWidth: 4,
          dotData: const FlDotData(show: true),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(colors: [colorAccent.withOpacity(0.3), colorPrimary.withOpacity(0.3)]),
          ),
        ),
      ],
    );
  }
}